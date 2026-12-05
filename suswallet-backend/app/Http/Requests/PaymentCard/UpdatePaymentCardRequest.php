<?php

namespace App\Http\Requests\PaymentCard;

class UpdatePaymentCardRequest extends PaymentCardRequest
{
    /**
     * @return array<string, list<mixed>>
     */
    public function rules(): array
    {
        return $this->paymentCardRules(sometimes: true);
    }
}
