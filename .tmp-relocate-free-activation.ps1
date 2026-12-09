$ErrorActionPreference = 'Stop'
$frontRoot = Join-Path (Split-Path $PSScriptRoot -Parent) 'imperio-global-front'
$encoding = [System.Text.UTF8Encoding]::new($false)

function Replace-Once([string] $relativePath, [string] $old, [string] $new) {
    $path = Join-Path $frontRoot $relativePath
    $content = [System.IO.File]::ReadAllText($path).Replace("`r`n", "`n")
    $old = $old.Replace("`r`n", "`n")
    $new = $new.Replace("`r`n", "`n")
    if ($content.Contains($new)) { return }
    $index = $content.IndexOf($old, [System.StringComparison]::Ordinal)
    if ($index -lt 0) { throw "Missing expected anchor in $relativePath" }
    if ($content.IndexOf($old, $index + $old.Length, [System.StringComparison]::Ordinal) -ge 0) {
        throw "Anchor is not unique in $relativePath"
    }
    $content = $content.Remove($index, $old.Length).Insert($index, $new)
    [System.IO.File]::WriteAllText($path, $content.Replace("`n", "`r`n"), $encoding)
}

$profileTs = 'src/app/pages/admin/administrator/profile/profile-page/profile-page.component.ts'
Replace-Once $profileTs "import { ApiService } from '@shared/services/api.service';" "import { ApiService, FreeActivationProgress } from '@shared/services/api.service';"
Replace-Once $profileTs "  userModel!: UserModel;" "  userModel!: UserModel;`r`n  freeActivation?: FreeActivationProgress;`r`n  activationProgressError = false;"
Replace-Once $profileTs @'
  ngOnInit(): void {
    this.loadCurrentUser();
    this.startCycleCountdown();
  }
'@ @'
  ngOnInit(): void {
    this.loadCurrentUser();
    this.loadFreeActivationProgress();
    this.startCycleCountdown();
  }
'@
Replace-Once $profileTs "  private startCycleCountdown(): void {" @'
  private loadFreeActivationProgress(): void {
    this.apiService.getFreeActivationProgress()
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: response => {
          this.freeActivation = response.data;
          this.activationProgressError = false;
        },
        error: () => this.activationProgressError = true,
      });
  }

  public activationProgressPercent(): number {
    if (!this.freeActivation?.required_directs) return 0;
    return Math.min(100, this.freeActivation.qualified_directs * 100 / this.freeActivation.required_directs);
  }

  private startCycleCountdown(): void {
'@

$profileMarkup = @'
  <section class="free-activation" *ngIf="freeActivation as progress" aria-labelledby="free-activation-title">
    <div class="free-activation__glow" aria-hidden="true"></div>
    <header class="free-activation__header">
      <span class="free-activation__icon"><i class="fa-solid fa-bolt" aria-hidden="true"></i></span>
      <div>
        <p class="free-activation__eyebrow">Beneficio de este periodo</p>
        <h2 id="free-activation-title">Activa gratis con tu equipo</h2>
      </div>
      <span class="free-activation__period">{{ progress.period }}</span>
    </header>
    <div class="free-activation__body">
      <div class="free-activation__summary">
        <ng-container *ngIf="progress.eligible; else pendingActivation">
          <h3>&iexcl;Activaci&oacute;n gratis ganada!</h3>
          <p>Tus tres directos calificaron con la activaci&oacute;n alta. Tu actividad est&aacute; cubierta este periodo.</p>
        </ng-container>
        <ng-template #pendingActivation>
          <h3>{{ progress.qualified_directs }} de {{ progress.required_directs }} directos calificados</h3>
          <p>Te faltan {{ progress.remaining_directs }} directo{{ progress.remaining_directs === 1 ? '' : 's' }} con activaci&oacute;n alta para ganar tu activaci&oacute;n gratis.</p>
        </ng-template>
        <div class="free-activation__progress" role="progressbar" [attr.aria-valuenow]="progress.qualified_directs" [attr.aria-valuemin]="0" [attr.aria-valuemax]="progress.required_directs" aria-label="Directos calificados para activaci&oacute;n gratis">
          <span [style.width.%]="activationProgressPercent()"></span>
        </div>
        <p class="free-activation__rule">Cada directo debe cumplir {{ progress.high_activation.minimum_points | number:'1.0-0' }} puntos y S/ {{ progress.high_activation.minimum_amount | number:'1.0-2' }} en el mismo periodo.<ng-container *ngIf="progress.high_activation.minimum_products > 0"> Si completa la activaci&oacute;n con compras de productos, debe comprar al menos {{ progress.high_activation.minimum_products }} unidades.</ng-container></p>
      </div>
      <ul class="free-activation__directs" *ngIf="progress.directs.length">
        <li *ngFor="let direct of progress.directs">
          <span class="free-activation__member"><strong>{{ direct.name }}</strong><small>{{ direct.uuid }}</small></span>
          <span class="free-activation__status" [class.is-qualified]="direct.qualifies">
            <i class="fa-solid" [ngClass]="direct.qualifies ? 'fa-circle-check' : 'fa-clock'" aria-hidden="true"></i>
            {{ direct.qualifies ? 'Califica' : 'Pendiente' }}
          </span>
        </li>
      </ul>
      <p class="free-activation__empty" *ngIf="!progress.directs.length">A&uacute;n no tienes afiliados directos. Invita a tu primer socio para empezar.</p>
    </div>
  </section>
  <p class="free-activation__error" *ngIf="activationProgressError" role="status">No se pudo cargar el progreso de activaci&oacute;n gratis.</p>
'@
$profileHtml = 'src/app/pages/admin/administrator/profile/profile-page/profile-page.component.html'
Replace-Once $profileHtml "  </header>`r`n`r`n  <nz-row" ("  </header>`r`n`r`n" + $profileMarkup + "`r`n`r`n  <nz-row")

$profileScss = Join-Path $frontRoot 'src/app/pages/admin/administrator/profile/profile-page/profile-page.component.scss'
$scss = [System.IO.File]::ReadAllText($profileScss)
if (!$scss.Contains('.free-activation {')) {
    $styles = @'

.free-activation {
  position: relative; isolation: isolate; overflow: hidden; margin: 20px 0 28px;
  border: 1px solid rgba(8, 102, 255, .42); border-radius: 20px; color: #173555;
  background: linear-gradient(145deg, #fff 0%, #f4f8ff 70%, #eaf2ff 100%);
  box-shadow: 0 12px 30px rgba(8, 102, 255, .13);
}
.free-activation__glow { position: absolute; z-index: -1; width: 240px; height: 240px; top: -170px; right: 8%; border-radius: 50%; background: rgba(8, 102, 255, .12); }
.free-activation__header { display: flex; align-items: center; gap: 14px; padding: 20px 24px; color: #fff; background: linear-gradient(120deg, #0646bd, #0866ff 62%, #168cff); }
.free-activation__icon { display: grid; place-items: center; flex: 0 0 46px; height: 46px; border: 1px solid rgba(255,255,255,.4); border-radius: 14px; background: rgba(255,255,255,.16); font-size: 20px; }
.free-activation__eyebrow { margin: 0 0 2px; color: rgba(255,255,255,.78); font-size: 11px; font-weight: 700; letter-spacing: .1em; text-transform: uppercase; }
.free-activation__header h2 { margin: 0; color: #fff; font-size: clamp(18px, 2.3vw, 23px); font-weight: 800; }
.free-activation__period { margin-left: auto; padding: 5px 10px; border: 1px solid rgba(255,255,255,.35); border-radius: 99px; color: #fff; font-size: 12px; font-weight: 700; }
.free-activation__body { display: grid; grid-template-columns: minmax(0, 1.15fr) minmax(240px, .85fr); gap: 22px; padding: 22px 24px; }
.free-activation__summary h3 { margin: 0 0 5px; color: #073b91; font-size: 18px; font-weight: 800; }
.free-activation__summary p { margin: 0; color: #405872; }
.free-activation__progress { height: 11px; margin: 16px 0 9px; overflow: hidden; border-radius: 99px; background: #dce9ff; }
.free-activation__progress span { display: block; height: 100%; border-radius: inherit; background: linear-gradient(90deg, #0646bd, #0866ff, #39a6ff); transition: width .3s ease; }
.free-activation__summary .free-activation__rule { color: #60758d; font-size: 12px; }
.free-activation__directs { align-self: start; max-height: 220px; overflow: auto; margin: 0; padding: 0; list-style: none; }
.free-activation__directs li { display: flex; justify-content: space-between; align-items: center; gap: 12px; padding: 9px 0; border-bottom: 1px solid #dce7f5; }
.free-activation__member { display: grid; min-width: 0; }
.free-activation__member strong { overflow: hidden; color: #173555; text-overflow: ellipsis; white-space: nowrap; }
.free-activation__member small { color: #71849a; }
.free-activation__status { flex: 0 0 auto; color: #657b94; font-size: 12px; font-weight: 700; }
.free-activation__status.is-qualified { color: #087d59; }
.free-activation__empty, .free-activation__error { margin: 0 24px 18px; color: #60758d; }
.free-activation__error { color: #a33232; }
@media (max-width: 680px) {
  .free-activation__header { padding: 17px; }
  .free-activation__period { align-self: flex-start; }
  .free-activation__body { grid-template-columns: 1fr; gap: 13px; padding: 18px 17px; }
}
'@
    [System.IO.File]::WriteAllText($profileScss, $scss.TrimEnd([char]13,[char]10) + $styles + "`r`n", $encoding)
}

# The reachable dashboard is /admin/profile; remove the earlier card from the unused /admin/home component.
$homeHtmlPath = Join-Path $frontRoot 'src/app/pages/admin/dashboard/dashboard.component.html'
$homeHtml = [System.IO.File]::ReadAllText($homeHtmlPath)
$cardIndex = $homeHtml.IndexOf('<section class="free-activation"', [System.StringComparison]::Ordinal)
if ($cardIndex -ge 0) { [System.IO.File]::WriteAllText($homeHtmlPath, $homeHtml.Substring(0, $cardIndex).TrimEnd() + "`r`n", $encoding) }
$homeTs = @'
import { Component, OnInit } from '@angular/core';
import { ApiService } from '@shared/services/api.service';
import { UserModel } from '@shared/services/models/user.interface';
import { getProfileName } from '@shared/utilities/functions';

@Component({
    selector: 'app-dashboard',
    templateUrl: './dashboard.component.html',
})

export class DashboardComponent implements OnInit {

    userModel!: UserModel;

    profileName: string = getProfileName();

    constructor(
        private apiService: ApiService
    ) { }

    ngOnInit(): void {
        this.getUserCurrent();
    }

    getUserCurrent(): void {
        this.apiService.getAuthenticationUser().subscribe(
            (response) => {
                this.userModel = response.data;
            }
        );
    }
}
'@
[System.IO.File]::WriteAllText((Join-Path $frontRoot 'src/app/pages/admin/dashboard/dashboard.component.ts'), $homeTs + "`r`n", $encoding)
$homeScss = Join-Path $frontRoot 'src/app/pages/admin/dashboard/dashboard.component.scss'
if (Test-Path -LiteralPath $homeScss) { Remove-Item -LiteralPath $homeScss }
Write-Output 'Free-activation progress moved to the reachable member dashboard.'
