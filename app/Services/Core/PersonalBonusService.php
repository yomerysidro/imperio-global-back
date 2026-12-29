<?php

namespace App\Services\Core;

use App\Models\PaymentOrderPoint;
use App\Models\PaymentProductOrder;
use App\Models\User;

class PersonalBonusService
{
    public const BLOCK = 200;
    public const RATE = 5;

    public static function progress(float $points): array
    {
        $points = round($points, 2);
        $blocks = (int) floor($points / self::BLOCK);
        $advance = round($points - $blocks * self::BLOCK, 2);

        return [
            'points' => $points, 'block' => self::BLOCK, 'blocks' => $blocks, 'rate' => self::RATE,
            'advance' => $advance, 'remaining' => round(self::BLOCK - $advance, 2),
            'earned' => $blocks * self::BLOCK * self::RATE / 100,
        ];
    }

    public function summary(User $user, bool $lock = false): array
    {
        // Una fila por venta, aunque tenga varios detalles o asientos de puntos.
        $orders = PaymentProductOrder::where('user_id', $user->id)
            ->whereBetween('created_at', [now()->startOfMonth(), now()->endOfMonth()])
            ->whereIn('state', [PaymentProductOrder::PAGADO, PaymentProductOrder::ENVIADO])
            ->whereHas('pack', fn ($q) => $q->where('category', 'Producto'))
            ->whereHas('details')
            ->when($lock, fn ($q) => $q->lockForUpdate())
            ->with('details')->get();

        return self::progress($orders->sum('points')) + [
            'period' => now()->format('Y-m'),
            'quantity' => $orders->sum(fn ($order) => $order->details->sum('quantity')),
            'amount' => round($orders->sum('amount'), 2),
        ];
    }

    // Dentro de la transacción de compra o anulación. Un saldo por socio y mes.
    public function sync(User $user, ?string $reference = null): array
    {
        User::whereKey($user->id)->lockForUpdate()->firstOrFail();
        $summary = $this->summary($user, true);
        $entry = PaymentOrderPoint::where('user_code', $user->uuid)
            ->where('type', PaymentOrderPoint::PERSONAL_BONUS)
            ->whereBetween('created_at', [now()->startOfMonth(), now()->endOfMonth()])
            ->lockForUpdate()->first();
        if ($entry) {
            $entry->update(['point' => $summary['earned'], 'state' => $summary['earned'] > 0]);
        } elseif ($summary['earned'] > 0 && $reference) {
            PaymentOrderPoint::create([
                'payment_order_id' => $reference, 'user_code' => $user->uuid,
                'user_id' => $user->id, 'sponsor_code' => $user->uuid,
                'point' => $summary['earned'], 'payment' => 0,
                'type' => PaymentOrderPoint::PERSONAL_BONUS, 'state' => true,
            ]);
        }
        return $summary;
    }
}
