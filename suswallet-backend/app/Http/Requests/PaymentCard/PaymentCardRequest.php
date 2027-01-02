<?php

namespace App\Http\Requests\PaymentCard;

use App\Enums\CardBrand;
use App\Rules\CardNotExpired;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

abstract class PaymentCardRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $merges = [];

        if (is_string($this->input('nickname'))) {
            $merges['nickname'] = trim($this->input('nickname'));
        }

        if (is_string($this->input('brand'))) {
            $merges['brand'] = strtoupper(trim($this->input('brand')));
        }

        if (is_string($this->input('last_four'))) {
            $merges['last_four'] = trim($this->input('last_four'));
        }

        if (is_string($this->input('expiry'))) {
            $merges['expiry'] = trim($this->input('expiry'));
        }

        if ($merges !== []) {
            $this->merge($merges);
        }
    }

    /**
     * @return array<string, list<mixed>>
     */
    protected function paymentCardRules(bool $sometimes = false): array
    {
        $prefix = $sometimes ? ['sometimes'] : [];

        return [
            'nickname' => [...$prefix, 'required', 'string', 'min:2', 'max:60'],
            'brand' => [...$prefix, 'required', 'string', Rule::enum(CardBrand::class)],
            'last_four' => [...$prefix, 'required', 'string', 'digits:4'],
            'expiry' => [...$prefix, 'required', 'string', 'regex:/^(0[1-9]|1[0-2])\/\d{2}$/', new CardNotExpired],
            'is_default' => ['sometimes', 'boolean'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'last_four.digits' => 'Enter the last 4 digits of the card.',
            'expiry.regex' => 'Expiry must be in MM/YY format (e.g. 08/28).',
        ];
    }
}
