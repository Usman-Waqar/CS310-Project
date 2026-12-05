<?php

namespace App\Http\Requests\Transaction;

use App\Http\Requests\Concerns\NormalizesSusWalletInput;
use Illuminate\Foundation\Http\FormRequest;

class DepositRequest extends FormRequest
{
    use NormalizesSusWalletInput;

    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $cardId = $this->input('payment_card_id');

        if (is_string($cardId) && trim($cardId) !== '') {
            $this->merge([
                'payment_card_id' => strtolower(trim($cardId)),
            ]);
        }
    }

    /**
     * @return array<string, list<string>>
     */
    public function rules(): array
    {
        return [
            'amount' => $this->amountRules('10', '5000'),
            'idempotency_key' => $this->idempotencyKeyRules(),
            'payment_card_id' => ['nullable', 'uuid'],
        ];
    }
}
