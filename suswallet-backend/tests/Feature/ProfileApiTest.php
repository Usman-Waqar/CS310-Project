<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\Vendor;
use App\Rules\PhoneNumber;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use RuntimeException;
use Tests\TestCase;

class ProfileApiTest extends TestCase
{
    use RefreshDatabase;

    private User $student;

    protected function setUp(): void
    {
        parent::setUp();

        Vendor::seedDefaults();

        $this->student = User::factory()->create([
            'student_id' => '00031234',
            'su_username' => 'student',
            'email' => 'student@sabanciuniv.edu',
            'full_name' => 'Student Name',
            'phone' => '+905321234512',
            'password' => Hash::make('password123'),
        ]);
    }

    public function test_profile_phone_validation_rejects_invalid_numbers_with_single_error(): void
    {
        Sanctum::actingAs($this->student);

        $invalidPhones = [
            '-------',
            '+90----532---1234',
            '(12)(34)(56)(7)',
            '+90 () 532 123 45 12',
            '+9053212345123456',
            "+90\t5321234512",
            str_repeat('-', 26),
        ];

        foreach ($invalidPhones as $invalidPhone) {
            $response = $this->patchJson('/api/v1/profile', [
                'phone' => $invalidPhone,
            ]);

            $response->assertStatus(422)
                ->assertJsonPath('errors.phone', [PhoneNumber::ERROR_MESSAGE]);
        }

        // Non-string phone emits a single string-type error without stacking PhoneNumber::ERROR_MESSAGE
        $nonStringResponse = $this->patchJson('/api/v1/profile', [
            'phone' => 1234567,
        ]);

        $nonStringResponse->assertStatus(422)
            ->assertJsonCount(1, 'errors.phone')
            ->assertJsonValidationErrors(['phone']);

        $this->assertNotSame(PhoneNumber::ERROR_MESSAGE, $nonStringResponse->json('errors.phone.0'));
    }

    public function test_profile_phone_updates_masking_and_clearing_via_http(): void
    {
        Sanctum::actingAs($this->student);

        $this->patchJson('/api/v1/profile', [
            'phone' => '  +90 (532) 123-45-12  ',
        ])->assertOk()
            ->assertJsonPath('data.phone', '+90 (532) 123-45-12')
            ->assertJsonPath('data.masked_phone', '+90 5** *** ** 12');

        $this->patchJson('/api/v1/profile', [
            'phone' => "+90\u{00A0}532\u{202F}123\u{00A0}45\u{00A0}12",
        ])->assertOk()
            ->assertJsonPath('data.phone', '+90 532 123 45 12')
            ->assertJsonPath('data.masked_phone', '+90 5** *** ** 12');

        $this->patchJson('/api/v1/profile', [
            'phone' => "+1\u{00A0}415\u{202F}555-0199",
        ])->assertOk()
            ->assertJsonPath('data.phone', '+1 415 555-0199')
            ->assertJsonPath('data.masked_phone', '+1 ******** 99');

        $this->patchJson('/api/v1/profile', [
            'phone' => '0532 123 45 12',
        ])->assertOk()
            ->assertJsonPath('data.phone', '0532 123 45 12')
            ->assertJsonPath('data.masked_phone', '05** *** ** 12');

        $this->patchJson('/api/v1/profile', [
            'phone' => '+994 (50) 123-45-67890',
        ])->assertOk()
            ->assertJsonPath('data.phone', '+994 (50) 123-45-67890')
            ->assertJsonPath('data.masked_phone', '+994 ********** 90');

        foreach ([null, '', '   ', "\u{00A0}\u{202F}"] as $clearValue) {
            $this->patchJson('/api/v1/profile', [
                'phone' => '+905321234512',
            ])->assertOk();

            $this->patchJson('/api/v1/profile', [
                'phone' => $clearValue,
            ])->assertOk()
                ->assertJsonPath('data.phone', null)
                ->assertJsonPath('data.masked_phone', null);

            $this->assertNull($this->student->fresh()->phone);
        }
    }

    public function test_profile_avatar_enforces_size_boundary_and_mime_types(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->student);

        $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->image('ok.jpg')->size(2048),
        ], ['Accept' => 'application/json'])->assertOk();

        $tooLargeResponse = $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->image('big.jpg')->size(2049),
        ], ['Accept' => 'application/json']);

        $tooLargeResponse->assertStatus(422)
            ->assertJsonValidationErrors(['avatar']);
        $this->assertStringContainsString('2048', (string) $tooLargeResponse->json('errors.avatar.0'));

        $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->image('anim.gif'),
        ], ['Accept' => 'application/json'])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['avatar']);

        $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->create('notes.txt', 10, 'text/plain'),
        ], ['Accept' => 'application/json'])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['avatar']);
    }

    public function test_profile_avatar_update_preserves_old_file_and_cleans_up_new_upload_if_save_fails(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->student);

        $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->image('initial.jpg'),
        ], ['Accept' => 'application/json'])->assertOk();

        $initialAvatarPath = (string) $this->student->fresh()->avatar_path;
        $initialRelativePath = substr($initialAvatarPath, strlen('/storage/'));
        Storage::disk('public')->assertExists($initialRelativePath);

        User::updating(static function (): void {
            throw new RuntimeException('Simulated DB failure');
        });

        try {
            $this->post('/api/v1/profile', [
                'avatar' => UploadedFile::fake()->image('replacement.jpg'),
            ], ['Accept' => 'application/json'])->assertStatus(500);

            Storage::disk('public')->assertExists($initialRelativePath);
            $this->assertSame([$initialRelativePath], Storage::disk('public')->files('avatars'));
            $this->assertSame($initialAvatarPath, $this->student->fresh()->avatar_path);

            $this->patchJson('/api/v1/profile', [
                'avatar_path' => null,
            ])->assertStatus(500);

            Storage::disk('public')->assertExists($initialRelativePath);
            $this->assertSame($initialAvatarPath, $this->student->fresh()->avatar_path);
        } finally {
            User::getEventDispatcher()->forget('eloquent.updating: '.User::class);
        }

        // Subsequent removal on the same actingAs instance succeeds and removes the old file
        $this->patchJson('/api/v1/profile', [
            'avatar_path' => null,
        ])->assertOk()
            ->assertJsonPath('data.avatar_path', null)
            ->assertJsonPath('data.avatar_url', null);

        Storage::disk('public')->assertMissing($initialRelativePath);
        $this->assertNull($this->student->fresh()->avatar_path);

        // Confirm User::created auto-provisioning remains intact after forgetting updating listeners
        $newStudent = User::factory()->create();
        $this->assertSame(4, $newStudent->wallets()->count());
    }

    public function test_profile_update_handles_noop_text_only_and_upload_to_upload_avatar_replacement(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->student);

        // 1. Upload initial avatar
        $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->image('first.jpg'),
        ], ['Accept' => 'application/json'])->assertOk();

        $firstAvatarPath = (string) $this->student->fresh()->avatar_path;
        $firstRelativePath = substr($firstAvatarPath, strlen('/storage/'));
        Storage::disk('public')->assertExists($firstRelativePath);

        // 2. Empty PATCH {} is a safe no-op that preserves profile attributes and avatar file
        $this->patchJson('/api/v1/profile', [])
            ->assertOk()
            ->assertJsonPath('data.full_name', 'Student Name')
            ->assertJsonPath('data.phone', '+905321234512')
            ->assertJsonPath('data.avatar_path', $firstAvatarPath);

        Storage::disk('public')->assertExists($firstRelativePath);

        // 3. Text-only PATCH updates name/phone while leaving stored avatar untouched
        $this->patchJson('/api/v1/profile', [
            'full_name' => 'Renamed Student',
            'phone' => '+90 532 123 45 12',
        ])->assertOk()
            ->assertJsonPath('data.full_name', 'Renamed Student')
            ->assertJsonPath('data.initials', 'RS')
            ->assertJsonPath('data.phone', '+90 532 123 45 12')
            ->assertJsonPath('data.masked_phone', '+90 5** *** ** 12')
            ->assertJsonPath('data.avatar_path', $firstAvatarPath);

        Storage::disk('public')->assertExists($firstRelativePath);

        // 4. Direct upload-to-upload replacement stores new avatar and deletes previous avatar file
        $this->post('/api/v1/profile', [
            'avatar' => UploadedFile::fake()->image('second.jpg'),
        ], ['Accept' => 'application/json'])->assertOk();

        $secondAvatarPath = (string) $this->student->fresh()->avatar_path;
        $secondRelativePath = substr($secondAvatarPath, strlen('/storage/'));

        $this->assertNotSame($firstAvatarPath, $secondAvatarPath);
        Storage::disk('public')->assertMissing($firstRelativePath);
        Storage::disk('public')->assertExists($secondRelativePath);
        $this->assertSame([$secondRelativePath], Storage::disk('public')->files('avatars'));
    }
}
