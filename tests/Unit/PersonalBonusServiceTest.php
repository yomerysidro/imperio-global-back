<?php

namespace Tests\Unit;

use App\Exports\ReportExcelUsers;
use App\Models\PaymentOrderPoint;
use App\Services\Core\FinancialLedgerService;
use App\Services\Core\PersonalBonusService;
use PHPUnit\Framework\TestCase;

class PersonalBonusServiceTest extends TestCase
{
    public function test_commission_is_reported_once_and_purchase_points_are_excluded(): void
    {
        $summary = (new FinancialLedgerService())->summarizeMovements(collect([
            ['type' => PaymentOrderPoint::COMPRA, 'point' => 400],
            ['type' => PaymentOrderPoint::PERSONAL_BONUS, 'point' => 20],
            ['type' => PaymentOrderPoint::PATROCINIO, 'point' => 15],
            ['type' => PaymentOrderPoint::RESIDUAL, 'point' => 7],
            ['type' => PaymentOrderPoint::INFINITO, 'point' => 3],
        ]));
        self::assertSame(20.0, $summary['personal_bonus']);
        self::assertSame(45.0, $summary['total_comisiones']);
        self::assertSame('Comisión personal (S/)', (new ReportExcelUsers([]))->headings()[4]);
    }

    public function test_only_complete_personal_blocks_earn_commission(): void
    {
        foreach ([
            [0, 0, 0, 200],
            [50, 0, 50, 150],
            [199.99, 0, 199.99, 0.01],
            [200, 1, 0, 200],
            [350, 1, 150, 50],
            [400, 2, 0, 200],
            [650, 3, 50, 150],
        ] as [$points, $blocks, $advance, $remaining]) {
            $bonus = PersonalBonusService::progress($points);
            self::assertSame($blocks, $bonus['blocks']);
            self::assertEquals($blocks * 10, $bonus['earned']);
            self::assertEquals($advance, $bonus['advance']);
            self::assertEquals($remaining, $bonus['remaining']);
        }
    }
}
