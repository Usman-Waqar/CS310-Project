<?php

namespace App\Models;

use App\Enums\CardBrand;
use Database\Factories\PaymentCardFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'user_id',
    'nickname',
    'brand',
    'last_four',
    'expiry',
    'is_default',
])]
class PaymentCard extends Model
{
    /** @use HasFactory<PaymentCardFactory> */
    use HasFactory, HasUuids;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'brand' => CardBrand::class,
            'is_default' => 'boolean',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function brandValue(): string
    {
        return $this->brand instanceof CardBrand ? $this->brand->value : (string) $this->brand;
    }

    public function maskedLabel(): string
    {
        return $this->nickname.' •••• '.$this->last_four;
    }
}
