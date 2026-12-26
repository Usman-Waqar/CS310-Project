<?php

namespace Tests\Unit;

use App\Models\User;
use App\Rules\PhoneNumber;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class ProfilePhoneTest extends TestCase
{
    #[DataProvider('maskedPhoneProvider')]
    public function test_masked_phone_formats_turkish_international_and_fallback_numbers(?string $phone, ?string $expected): void
    {
        $user = new User(['phone' => $phone]);

        $this->assertSame($expected, $user->maskedPhone());
    }

    /**
     * @return array<string, array{0: ?string, 1: ?string}>
     */
    public static function maskedPhoneProvider(): array
    {
        return [
            'null phone' => [null, null],
            'empty phone' => ['', null],
            'ascii spaces only' => ['   ', null],
            'unicode nbsp and nnbsp only' => ["\u{00A0}\u{202F}", null],
            'short six digits' => ['123456', '123456'],
            'padded short six digits' => ['  123456  ', '123456'],
            'tr +90 compact' => ['+905321234512', '+90 5** *** ** 12'],
            'tr +90 spaced' => ['+90 532 123 45 12', '+90 5** *** ** 12'],
            'tr +90 hyphenated' => ['+90-532-123-45-12', '+90 5** *** ** 12'],
            'tr +90 parens spaced' => ['+90 (532) 123 45 12', '+90 5** *** ** 12'],
            'tr +90 parens hyphenated' => ['+90 (532) 123-45-12', '+90 5** *** ** 12'],
            'tr +90 compact parens' => ['+90(532)1234512', '+90 5** *** ** 12'],
            'tr +90 nbsp' => ["+90\u{00A0}532 123 45 12", '+90 5** *** ** 12'],
            'tr +90 landline' => ['+90 216 483 90 00', '+90 2** *** ** 00'],
            'tr local 0532 compact' => ['05321234512', '05** *** ** 12'],
            'tr local 0532 spaced' => ['0532 123 45 12', '05** *** ** 12'],
            'tr local 0 parens' => ['0 (532) 123-45-12', '05** *** ** 12'],
            'tr local landline' => ['0216 483 90 00', '02** *** ** 00'],
            'us +1 spaced' => ['+1 415 555 0199', '+1 ******** 99'],
            'us +1 parens' => ['+1 (415) 555-0199', '+1 ******** 99'],
            'us +1 compact parens' => ['+1(415)555-0199', '+1 ******** 99'],
            'us +1 nbsp after country code' => ["+1\u{00A0}415 555 0199", '+1 ******** 99'],
            'us +1 outer and inner nbsp' => ["\u{00A0}+1\u{00A0}415 555 0199\u{00A0}", '+1 ******** 99'],
            'uk +44 spaced' => ['+44 7911 123456', '+44 ******** 56'],
            'uk +44 nnbsp after country code' => ["+44\u{202F}7911 123456", '+44 ******** 56'],
            'uk +44 with trunk zero' => ['+44 (0) 7911 123456', '+44 ********* 56'],
            'az +994 spaced' => ['+994 50 123 45 67', '+994 ******* 67'],
            'az +994 15 digits formatted' => ['+994 (50) 123-45-67890', '+994 ********** 90'],
            'tr +90 overlength formatted' => ['+90 (532) 123 45 1234', '+90 ********** 34'],
            'unformatted international +1' => ['+14155550199', '+14 ******* 99'],
            'local area parens hyphenated' => ['(532) 123-4567', '532 ***** 67'],
            'local area parens compact' => ['(532)1234567', '532 ***** 67'],
            'seven digit subscriber' => ['1234567', '12 *** 67'],
            'eight digit subscriber' => ['12345678', '12 **** 78'],
        ];
    }

    #[DataProvider('validPhoneProvider')]
    public function test_phone_number_rule_accepts_valid_formats(string $phone): void
    {
        $rule = new PhoneNumber;
        $errors = [];

        $rule->validate('phone', $phone, static function (string $message) use (&$errors): void {
            $errors[] = $message;
        });

        $this->assertSame([], $errors);
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function validPhoneProvider(): array
    {
        return [
            'tr +90 compact' => ['+905321234512'],
            'tr +90 spaced' => ['+90 532 123 45 12'],
            'tr +90 hyphenated' => ['+90-532-123-45-12'],
            'tr +90 parens spaced' => ['+90 (532) 123 45 12'],
            'tr +90 parens hyphenated' => ['+90 (532) 123-45-12'],
            'tr +90 compact parens' => ['+90(532)1234512'],
            'tr +90 landline' => ['+90 216 483 90 00'],
            'tr local 0532 compact' => ['05321234512'],
            'tr local 0532 spaced' => ['0532 123 45 12'],
            'tr local 0 parens' => ['0 (532) 123-45-12'],
            'tr local landline' => ['0216 483 90 00'],
            'us +1 spaced' => ['+1 415 555 0199'],
            'us +1 parens' => ['+1 (415) 555-0199'],
            'us +1 compact parens' => ['+1(415)555-0199'],
            'uk +44 spaced' => ['+44 7911 123456'],
            'uk +44 trunk zero' => ['+44 (0) 7911 123456'],
            'az +994 spaced' => ['+994 50 123 45 67'],
            'az +994 15 digits 22 chars' => ['+994 (50) 123-45-67890'],
            'unformatted international +1' => ['+14155550199'],
            'local area parens hyphenated' => ['(532) 123-4567'],
            'local area parens compact' => ['(532)1234567'],
            'min seven digits' => ['1234567'],
            'eight digits' => ['12345678'],
        ];
    }

    #[DataProvider('invalidPhoneProvider')]
    public function test_phone_number_rule_rejects_invalid_formats(string $phone): void
    {
        $rule = new PhoneNumber;
        $errors = [];

        $rule->validate('phone', $phone, static function (string $message) use (&$errors): void {
            $errors[] = $message;
        });

        $this->assertSame([PhoneNumber::ERROR_MESSAGE], $errors);
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function invalidPhoneProvider(): array
    {
        return [
            'only hyphens' => ['-------'],
            'letters' => ['not-a-phone'],
            'too few digits' => ['12345'],
            'sixteen digits exceeds e164' => ['+9053212345123456'],
            'exceeds 25 chars' => ['+90 (532) 123-45-678901234'],
            'exceeds 25 chars with 14 digits' => ['+90 5 3 2 1 2 3 4 5 1 2 3 4'],
            'plus inside parens' => ['(+90) 532 123 45 12'],
            'plus directly before parens' => ['+(532) 123 45 12'],
            'empty parens' => ['+90 () 532 123 45 12'],
            'nested parens' => ['+90 ((532)) 123 45 12'],
            'reversed parens' => ['+90 )532( 123 45 12'],
            'unbalanced closing parens' => [')))))))1234567'],
            'tab separator' => ["+90\t5321234512"],
            'trailing newline blocked by D modifier' => ["+905321234512\n"],
            'plus followed by hyphen' => ['+-1234567'],
            'leading hyphen' => ['-1234567890'],
            'trailing hyphen' => ['1234567890-'],
            'mid-string plus' => ['+123+4567'],
            'consecutive hyphens' => ['+90----532---1234'],
            'double spaces' => ['+90  532 123 45 12'],
            'space around hyphen' => ['+90 532 - 123 45 12'],
            'multiple paren groups' => ['(12)(34)(56)(7)'],
            'trailing paren group' => ['123456(7)'],
            'wrapping entire number in parens' => ['(1234567)'],
            'space inside parens' => ['(532 123) 4567'],
        ];
    }

    public function test_phone_number_rule_ignores_non_string_values(): void
    {
        $rule = new PhoneNumber;
        $errors = [];

        $rule->validate('phone', 1234567, static function (string $message) use (&$errors): void {
            $errors[] = $message;
        });

        $this->assertSame([], $errors);
    }

    #[DataProvider('initialsProvider')]
    public function test_initials_handles_standard_single_empty_and_unicode_whitespace_names(?string $fullName, string $expected): void
    {
        $user = new User(['full_name' => $fullName]);

        $this->assertSame($expected, $user->initials());
    }

    /**
     * @return array<string, array{0: ?string, 1: string}>
     */
    public static function initialsProvider(): array
    {
        return [
            'two words' => ['Student Name', 'SN'],
            'four words uses first and last' => ['Muhammad Usman Waqar Khan', 'MK'],
            'single word' => ['Alice', 'AL'],
            'null full name' => [null, 'SU'],
            'empty string' => ['', 'SU'],
            'ascii spaces only' => ['   ', 'SU'],
            'unicode nbsp and nnbsp only' => ["\u{00A0}\u{202F}", 'SU'],
            'turkish characters with nbsp separator' => ["Çağrı\u{00A0}Şahin", 'ÇŞ'],
            'outer and inner unicode spaces' => ["\u{00A0}Tunar\u{202F}Karimov\u{00A0}", 'TK'],
        ];
    }
}
