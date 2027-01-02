<?php

namespace App\Rules;

use Closure;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Translation\PotentiallyTranslatedString;

class CardNotExpired implements ValidationRule
{
    public const ERROR_MESSAGE = 'This card has expired.';

    /**
     * A card works until the last day of its expiry month (MM/YY).
     *
     * @param  Closure(string, ?string=): PotentiallyTranslatedString  $fail
     */
    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        // The format itself is checked by the regex rule.
        if (! is_string($value) || preg_match('/^(0[1-9]|1[0-2])\/(\d{2})$/D', $value, $parts) !== 1) {
            return;
        }

        if ([2000 + (int) $parts[2], (int) $parts[1]] < [now()->year, now()->month]) {
            $fail(self::ERROR_MESSAGE);
        }
    }
}
