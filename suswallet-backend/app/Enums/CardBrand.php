<?php

namespace App\Enums;

enum CardBrand: string
{
    case Visa = 'VISA';
    case Mastercard = 'MASTERCARD';
    case Troy = 'TROY';

    public function label(): string
    {
        return match ($this) {
            self::Visa => 'Visa',
            self::Mastercard => 'Mastercard',
            self::Troy => 'Troy',
        };
    }

    /**
     * @return list<string>
     */
    public static function values(): array
    {
        return array_column(self::cases(), 'value');
    }
}
