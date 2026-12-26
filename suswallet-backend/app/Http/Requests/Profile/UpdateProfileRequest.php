<?php

namespace App\Http\Requests\Profile;

use App\Rules\PhoneNumber;
use Illuminate\Foundation\Http\FormRequest;

class UpdateProfileRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $merges = [];

        if (is_string($this->input('full_name'))) {
            $merges['full_name'] = trim($this->input('full_name'));
        }

        if (is_string($this->input('phone'))) {
            $normalizedPhone = trim(str_replace(["\u{00A0}", "\u{202F}"], ' ', $this->input('phone')));
            $merges['phone'] = $normalizedPhone === '' ? null : $normalizedPhone;
        }

        if ($merges !== []) {
            $this->merge($merges);
        }
    }

    /**
     * @return array<string, list<mixed>>
     */
    public function rules(): array
    {
        return [
            'full_name' => ['sometimes', 'required', 'string', 'min:2', 'max:150'],
            'phone' => ['sometimes', 'nullable', 'string', new PhoneNumber],
            'avatar' => ['sometimes', 'nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
            'avatar_path' => ['sometimes', 'nullable', 'string', 'max:255', 'not_regex:/\.\./'],
        ];
    }

    /**
     * @return array{full_name?: string, phone?: ?string}
     */
    public function sanitizedAttributes(): array
    {
        $validated = $this->validated();
        $attributes = [];

        if (array_key_exists('full_name', $validated)) {
            $attributes['full_name'] = (string) $validated['full_name'];
        }

        if (array_key_exists('phone', $validated)) {
            $attributes['phone'] = $validated['phone'] !== null ? (string) $validated['phone'] : null;
        }

        return $attributes;
    }
}
