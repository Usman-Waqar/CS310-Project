<?php

namespace App\Http\Controllers\Api;

use App\Enums\ErrorCode;
use App\Http\Controllers\Controller;
use App\Http\Requests\PaymentCard\StorePaymentCardRequest;
use App\Http\Requests\PaymentCard\UpdatePaymentCardRequest;
use App\Http\Resources\PaymentCardResource;
use App\Services\PaymentCardService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentCardController extends Controller
{
    public function __construct(private readonly PaymentCardService $paymentCardService) {}

    public function index(Request $request): JsonResponse
    {
        $cards = $this->paymentCardService->listForUser($request->user());

        return response()->json([
            'data' => PaymentCardResource::collection($cards)->resolve($request),
        ]);
    }

    public function store(StorePaymentCardRequest $request): JsonResponse
    {
        $card = $this->paymentCardService->create($request->user(), $request->validated());

        return response()->json([
            'message' => 'Funding card added.',
            'data' => (new PaymentCardResource($card))->resolve($request),
        ], 201);
    }

    public function update(UpdatePaymentCardRequest $request, string $paymentCard): JsonResponse
    {
        $updatedCard = $this->paymentCardService->update(
            $request->user(),
            $paymentCard,
            $request->validated(),
        );

        if (! $updatedCard) {
            return ErrorCode::PaymentCardNotFound->toResponse();
        }

        return response()->json([
            'message' => 'Funding card updated.',
            'data' => (new PaymentCardResource($updatedCard))->resolve($request),
        ]);
    }

    public function destroy(Request $request, string $paymentCard): JsonResponse
    {
        if (! $this->paymentCardService->delete($request->user(), $paymentCard)) {
            return ErrorCode::PaymentCardNotFound->toResponse();
        }

        return response()->json([
            'message' => 'Funding card removed.',
        ]);
    }
}
