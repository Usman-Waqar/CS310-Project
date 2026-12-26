<?php

namespace App\Rules;

use Closure;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Translation\PotentiallyTranslatedString;

class PhoneNumber implements ValidationRule
{
    public const ERROR_MESSAGE = 'Enter a valid phone number (e.g. +90 532 123 45 12).';

    public const MAX_LENGTH = 25;

    private const PATTERN = '/^(?:\+?[0-9]+(?:[ -][0-9]+)*|(?:\+?[0-9]{1,4}[ -]?)?\([0-9]{1,5}\)[ -]?[0-9]+(?:[ -][0-9]+)*)$/D';

    /**
     * Run the validation rule.
     *
     * @param  Closure(string, ?string=): PotentiallyTranslatedString  $fail
     */
    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (! is_string($value)) {
            return;
        }

        if (mb_strlen($value) > self::MAX_LENGTH || preg_match(self::PATTERN, $value) !== 1) {
            $fail(self::ERROR_MESSAGE);

            return;
        }

        $digits = preg_replace('/[^0-9]+/', '', $value) ?? '';
        $digitCount = strlen($digits);

        if ($digitCount < 7 || $digitCount > 15) {
            $fail(self::ERROR_MESSAGE);
        }
    }
}
