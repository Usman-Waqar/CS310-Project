<?php

namespace App\Http\Requests\PaymentCard;

class StorePaymentCardRequest extends PaymentCardRequest
{
    /**
     * @return array<string, list<mixed>>
     */
    public function rules(): array
    {
        return $this->paymentCardRules();
    }
}
