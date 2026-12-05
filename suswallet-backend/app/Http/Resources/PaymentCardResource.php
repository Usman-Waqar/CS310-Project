<?php

namespace App\Http\Resources;

use App\Models\PaymentCard;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin PaymentCard */
class PaymentCardResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @return array{
     *     id: string,
     *     nickname: string,
     *     brand: string,
     *     last_four: string,
     *     expiry: string,
     *     is_default: bool,
     *     masked_label: string,
     *     created_at: ?string
     * }
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'nickname' => $this->nickname,
            'brand' => $this->brandValue(),
            'last_four' => $this->last_four,
            'expiry' => $this->expiry,
            'is_default' => $this->is_default,
            'masked_label' => $this->maskedLabel(),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
