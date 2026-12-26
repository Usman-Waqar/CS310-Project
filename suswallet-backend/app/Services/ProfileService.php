<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Throwable;

class ProfileService
{
    /**
     * Persist profile attribute and avatar changes atomically with respect to stored files.
     *
     * @param  array{full_name?: string, phone?: ?string}  $attributes
     */
    public function update(
        User $user,
        array $attributes,
        ?UploadedFile $avatarFile = null,
        bool $hasAvatarPathInput = false,
        ?string $avatarPathInput = null,
    ): User {
        $previousAvatarPath = $user->avatar_path;
        $uploadedRelativePath = null;
        $updates = $attributes;

        if ($avatarFile !== null) {
            $storedPath = $avatarFile->store('avatars', 'public');

            if ($storedPath === false) {
                throw new RuntimeException('Failed to store uploaded avatar.');
            }

            $uploadedRelativePath = $storedPath;
            $updates['avatar_path'] = '/storage/'.$uploadedRelativePath;
        } elseif ($hasAvatarPathInput) {
            $updates['avatar_path'] = $avatarPathInput;
        }

        if ($updates === []) {
            return $user;
        }

        try {
            if (! $user->update($updates)) {
                throw new RuntimeException('Failed to update user profile.');
            }
        } catch (Throwable $exception) {
            $user->setRawAttributes($user->getRawOriginal(), true);

            if ($uploadedRelativePath !== null) {
                Storage::disk('public')->delete($uploadedRelativePath);
            }

            throw $exception;
        }

        if (array_key_exists('avatar_path', $updates) && $previousAvatarPath !== $updates['avatar_path']) {
            $this->deleteStoredAvatar($user, $previousAvatarPath);
        }

        return $user;
    }

    private function deleteStoredAvatar(User $user, ?string $avatarPath): void
    {
        if ($avatarPath && str_starts_with($avatarPath, '/storage/avatars/')) {
            $stillReferenced = User::where('id', '!=', $user->id)
                ->where('avatar_path', $avatarPath)
                ->exists();

            if (! $stillReferenced) {
                $oldRelative = substr($avatarPath, strlen('/storage/'));
                Storage::disk('public')->delete($oldRelative);
            }
        }
    }
}
