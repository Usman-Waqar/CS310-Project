<?php

namespace App\Services;

use App\Models\PaymentCard;
use App\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class PaymentCardService
{
    /**
     * @return Collection<int, PaymentCard>
     */
    public function listForUser(User $user): Collection
    {
        return $user->paymentCards()
            ->orderByDesc('is_default')
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->get();
    }

    /**
     * @param  array{
     *     nickname: string,
     *     brand: string,
     *     last_four: string,
     *     expiry: string,
     *     is_default?: bool|int|string
     * }  $attributes
     */
    public function create(User $user, array $attributes): PaymentCard
    {
        return DB::transaction(function () use ($user, $attributes): PaymentCard {
            $this->lockUser($user);

            $hasExistingCards = $user->paymentCards()->exists();
            $shouldBeDefault = ! $hasExistingCards || filter_var($attributes['is_default'] ?? false, FILTER_VALIDATE_BOOLEAN);

            if ($shouldBeDefault && $hasExistingCards) {
                $user->paymentCards()->where('is_default', true)->update(['is_default' => false]);
            }

            return $user->paymentCards()->create([
                'nickname' => $attributes['nickname'],
                'brand' => $attributes['brand'],
                'last_four' => $attributes['last_four'],
                'expiry' => $attributes['expiry'],
                'is_default' => $shouldBeDefault,
            ]);
        });
    }

    /**
     * @param  array{
     *     nickname?: string,
     *     brand?: string,
     *     last_four?: string,
     *     expiry?: string,
     *     is_default?: bool|int|string
     * }  $attributes
     */
    public function update(User $user, string $cardId, array $attributes): ?PaymentCard
    {
        $normalizedCardId = strtolower(trim($cardId));

        if (! Str::isUuid($normalizedCardId)) {
            return null;
        }

        return DB::transaction(function () use ($user, $normalizedCardId, $attributes): ?PaymentCard {
            $this->lockUser($user);

            $cards = $user->paymentCards()
                ->orderByDesc('created_at')
                ->orderByDesc('id')
                ->get();

            /** @var PaymentCard|null $card */
            $card = $cards->firstWhere('id', $normalizedCardId);

            if (! $card) {
                return null;
            }

            if ($attributes === []) {
                return $card;
            }

            $wantsDefault = array_key_exists('is_default', $attributes)
                ? filter_var($attributes['is_default'], FILTER_VALIDATE_BOOLEAN)
                : null;

            if ($wantsDefault !== null) {
                $attributes['is_default'] = $wantsDefault;
            }

            /** @var PaymentCard|null $promoteReplacement */
            $promoteReplacement = null;

            if ($wantsDefault === true) {
                if (! $card->is_default) {
                    $user->paymentCards()
                        ->where('id', '!=', $card->id)
                        ->where('is_default', true)
                        ->update(['is_default' => false]);
                }
            } elseif ($wantsDefault === false && $card->is_default) {
                $promoteReplacement = $cards->firstWhere('id', '!=', $card->id);
                // Keep sole remaining card as default; otherwise demote before promoting replacement
                $attributes['is_default'] = $promoteReplacement === null;
            }

            $card->update($attributes);
            $promoteReplacement?->update(['is_default' => true]);

            return $card;
        });
    }

    public function delete(User $user, string $cardId): bool
    {
        $normalizedCardId = strtolower(trim($cardId));

        if (! Str::isUuid($normalizedCardId)) {
            return false;
        }

        return DB::transaction(function () use ($user, $normalizedCardId): bool {
            $this->lockUser($user);

            $cards = $user->paymentCards()
                ->orderByDesc('created_at')
                ->orderByDesc('id')
                ->get();

            /** @var PaymentCard|null $card */
            $card = $cards->firstWhere('id', $normalizedCardId);

            if (! $card) {
                return false;
            }

            $wasDefault = $card->is_default;
            $card->delete();

            if ($wasDefault) {
                /** @var PaymentCard|null $replacement */
                $replacement = $cards->firstWhere('id', '!=', $card->id);
                $replacement?->update(['is_default' => true]);
            }

            return true;
        });
    }

    /**
     * Serialize per-user card mutations so concurrent requests cannot race uq_payment_cards_user_default.
     */
    private function lockUser(User $user): void
    {
        User::whereKey($user->id)->lockForUpdate()->value('id');
    }
}
