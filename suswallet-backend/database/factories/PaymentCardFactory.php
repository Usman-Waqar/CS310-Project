<?php

namespace Database\Factories;

use App\Enums\CardBrand;
use App\Models\PaymentCard;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<PaymentCard>
 */
class PaymentCardFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'nickname' => fake()->randomElement(['Campus Debit', 'Savings Card', 'Allowance Card']),
            'brand' => fake()->randomElement(CardBrand::cases()),
            'last_four' => fake()->numerify('####'),
            'expiry' => sprintf('%02d/%02d', fake()->numberBetween(1, 12), fake()->numberBetween(27, 31)),
            'is_default' => false,
        ];
    }

    public function defaultCard(): static
    {
        return $this->state(fn (): array => [
            'is_default' => true,
        ]);
    }
}
