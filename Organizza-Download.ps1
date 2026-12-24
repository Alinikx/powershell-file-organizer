# PowerShell File Organizer 3.0.0
# Organize loose files only. No deletion or overwriting.
# Content is read only when -FindDuplicates is explicitly requested.
[CmdletBinding(DefaultParameterSetName='Organize')]
param(
    [Parameter(ParameterSetName='Organize')][string]$DownloadPath = (Join-Path $env:USERPROFILE 'Downloads'),
    [Parameter(ParameterSetName='Organize')][string]$ConfigPath,
    [Parameter(ParameterSetName='Organize')][switch]$FindDuplicates,
    [Parameter(ParameterSetName='Undo',Mandatory=$true)][switch]$Undo,
    [Parameter(ParameterSetName='Undo',Mandatory=$true)][string]$LogPath,
    [Parameter(ParameterSetName='Undo')][switch]$AllowLegacyUndo,
    [switch]$DryRun,
    [switch]$Yes,
    [switch]$NoOpen,
    # Internal desktop UI callbacks. CLI behavior is unchanged when omitted.
    [hashtable]$UiContext
)
$ErrorActionPreference = 'Stop'
$dupCategory = 'Duplicati'
$otherCategory = 'Altro'
$logName = '_organize-log.txt'
$reportName = 'Download-organizzati.html'
$organizerVersion = '3.0.0'

# The report is embedded as UTF-8 bytes; the external HTML is a development asset.
# Build-Executable.ps1 verifies that the embedded copy matches the editable template.
$embeddedReportBase64 = 'PCFkb2N0eXBlIGh0bWw+CjxodG1sIGxhbmc9Iml0Ij48aGVhZD48bWV0YSBjaGFyc2V0PSJVVEYtOCI+PG1ldGEgbmFtZT0idmlld3BvcnQiIGNvbnRlbnQ9IndpZHRoPWRldmljZS13aWR0aCwgaW5pdGlhbC1zY2FsZT0xIj48dGl0bGU+RG93bmxvYWQgaW4gb3JkaW5lPC90aXRsZT48c3R5bGU+Cjpyb290e2NvbG9yLXNjaGVtZTpkYXJrOy0tYmc6IzBlMTcyNjstLXBhbmVsOiMxOTI2M2E7LS1saW5lOiMzNDQ1NWQ7LS1tdXRlZDojYThiN2NjOy0tbWludDojNjhlMGFlfSp7Ym94LXNpemluZzpib3JkZXItYm94fWJvZHl7bWFyZ2luOjA7YmFja2dyb3VuZDpyYWRpYWwtZ3JhZGllbnQoZWxsaXBzZSBhdCAzMCUgMCUsIzIzMzY1MCx2YXIoLS1iZykgNjAlKTtjb2xvcjojZjNmNmZhO2ZvbnQ6MTZweCBzeXN0ZW0tdWksc2Fucy1zZXJpZjttaW4taGVpZ2h0OjEwMHZofW1haW57bWF4LXdpZHRoOjExODBweDttYXJnaW46YXV0bztwYWRkaW5nOjM4cHggMjRweH1oZWFkZXJ7ZGlzcGxheTpmbGV4O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6MTJweH1oMXtmb250LXNpemU6Y2xhbXAoMjhweCw1dncsNDdweCk7bGV0dGVyLXNwYWNpbmc6LS4wNGVtO21hcmdpbjowfXB7Y29sb3I6dmFyKC0tbXV0ZWQpO21hcmdpbjo4cHggMCAyMHB4fWJ1dHRvbntib3JkZXI6MXB4IHNvbGlkIHZhcigtLW1pbnQpO2JhY2tncm91bmQ6dmFyKC0tbWludCk7Y29sb3I6IzBlMTcyNjtib3JkZXItcmFkaXVzOjEycHg7cGFkZGluZzoxMnB4IDIwcHg7Zm9udC13ZWlnaHQ6NzAwO2N1cnNvcjpwb2ludGVyfWJ1dHRvbjpmb2N1cy12aXNpYmxle291dGxpbmU6M3B4IHNvbGlkIHdoaXRlfS5zdGF0c3tkaXNwbGF5OmdyaWQ7Z3JpZC10ZW1wbGF0ZS1jb2x1bW5zOnJlcGVhdCg1LDFmcik7Z2FwOjEwcHg7bWFyZ2luOjI2cHggMH0uc3RhdCwuZm9sZGVyLC5waWxle2JhY2tncm91bmQ6dmFyKC0tcGFuZWwpO2JvcmRlcjoxcHggc29saWQgdmFyKC0tbGluZSk7Ym9yZGVyLXJhZGl1czoxNnB4O3BhZGRpbmc6MTZweH0uc3RhdCBie2ZvbnQtc2l6ZTozMHB4O2Rpc3BsYXk6YmxvY2s7Y29sb3I6dmFyKC0tbWludCk7Zm9udC12YXJpYW50LW51bWVyaWM6dGFidWxhci1udW1zfS5zdGF0IHNwYW4sLmZvbGRlciBzbWFsbHtmb250LXNpemU6MTNweDtjb2xvcjp2YXIoLS1tdXRlZCl9LmJvYXJke3Bvc2l0aW9uOnJlbGF0aXZlO2Rpc3BsYXk6Z3JpZDtncmlkLXRlbXBsYXRlLWNvbHVtbnM6MjIwcHggMWZyO2dhcDoyNnB4O2FsaWduLWl0ZW1zOmNlbnRlcjttaW4taGVpZ2h0OjM2MHB4fS5waWxle3RleHQtYWxpZ246Y2VudGVyO2JhY2tncm91bmQ6IzE1MjAzNDtwYWRkaW5nOjMwcHggMTJweH0uc3RhY2t7aGVpZ2h0OjEwNHB4O3dpZHRoOjc4cHg7bWFyZ2luOjAgYXV0byAxM3B4O3Bvc2l0aW9uOnJlbGF0aXZlfS5wYXBlciwuZmx5e3dpZHRoOjM3cHg7aGVpZ2h0OjQ4cHg7Ym9yZGVyOjFweCBzb2xpZCAjOWJiOWQ1O2JvcmRlci1yYWRpdXM6NXB4O2JhY2tncm91bmQ6bGluZWFyLWdyYWRpZW50KDE0NWRlZywjZWVmNWZmLCM5MWFjYzgpO2JveC1zaGFkb3c6MCA2cHggMTVweCAjMDAwNX0ucGFwZXJ7cG9zaXRpb246YWJzb2x1dGU7d2lkdGg6NjBweDtoZWlnaHQ6NzdweDtsZWZ0OjhweDt0b3A6N3B4O3RyYW5zZm9ybTpyb3RhdGUodmFyKC0tcikpIHRyYW5zbGF0ZSh2YXIoLS14KSx2YXIoLS15KSl9LnBhcGVyOmFmdGVyLC5mbHk6YWZ0ZXJ7Y29udGVudDonJztwb3NpdGlvbjphYnNvbHV0ZTtsZWZ0OjhweDtyaWdodDo4cHg7dG9wOjE3cHg7aGVpZ2h0OjEycHg7Ym9yZGVyLXRvcDoycHggc29saWQgIzQ3NWY4MDtib3JkZXItYm90dG9tOjJweCBzb2xpZCAjNDc1ZjgwfS5waWxlIHN0cm9uZ3tkaXNwbGF5OmJsb2NrO2ZvbnQtc2l6ZTozOHB4fS5ncmlke2Rpc3BsYXk6Z3JpZDtncmlkLXRlbXBsYXRlLWNvbHVtbnM6cmVwZWF0KGF1dG8tZml0LG1pbm1heCgxNTBweCwxZnIpKTtnYXA6MTJweH0uZm9sZGVye21pbi1oZWlnaHQ6MTE2cHg7ZGlzcGxheTpncmlkO2FsaWduLWNvbnRlbnQ6Y2VudGVyO2p1c3RpZnktaXRlbXM6c3RhcnQ7Z2FwOjRweDtwb3NpdGlvbjpyZWxhdGl2ZX0uaWNvbnt3aWR0aDo0NXB4O2hlaWdodDozMHB4O2JhY2tncm91bmQ6I2Q3YTU0YTtib3JkZXItcmFkaXVzOjVweDtwb3NpdGlvbjpyZWxhdGl2ZTttYXJnaW46OHB4IDAgMnB4fS5pY29uOmJlZm9yZXtjb250ZW50OicnO3Bvc2l0aW9uOmFic29sdXRlO3RvcDotN3B4O2xlZnQ6MDt3aWR0aDoyM3B4O2hlaWdodDoxMHB4O2JhY2tncm91bmQ6I2Q3YTU0YTtib3JkZXItcmFkaXVzOjRweH0uZm9sZGVyIHN0cm9uZ3tmb250LXNpemU6MTVweH0uZm9sZGVyIGJ7Zm9udC1zaXplOjIycHg7Y29sb3I6dmFyKC0tbWludCl9LmZvbGRlci5wdWxzZXtib3gtc2hhZG93Omluc2V0IDAgMCAwIDJweCB2YXIoLS1taW50KX0uZmx5e3Bvc2l0aW9uOmZpeGVkO3otaW5kZXg6NTtwb2ludGVyLWV2ZW50czpub25lO3RvcDowO2xlZnQ6MDt3aWxsLWNoYW5nZTp0cmFuc2Zvcm19LnByb2dyZXNze2hlaWdodDo4cHg7YmFja2dyb3VuZDojMjYzNDRiO2JvcmRlci1yYWRpdXM6MTJweDtvdmVyZmxvdzpoaWRkZW47bWFyZ2luOjI2cHggMCAxMHB4fS5wcm9ncmVzcyBkaXZ7aGVpZ2h0OjEwMCU7d2lkdGg6MDtiYWNrZ3JvdW5kOnZhcigtLW1pbnQpO3RyYW5zaXRpb246bm9uZX0uc3RhdHVze2NvbG9yOnZhcigtLW11dGVkKTtmb250LXNpemU6MTRweH0ubm90ZXtmb250LXNpemU6MTNweDtjb2xvcjp2YXIoLS1tdXRlZCk7bWFyZ2luLXRvcDoyNHB4fUBtZWRpYShtYXgtd2lkdGg6NzAwcHgpe21haW57cGFkZGluZzoyNHB4IDEycHh9LnN0YXRze2dyaWQtdGVtcGxhdGUtY29sdW1uczpyZXBlYXQoMiwxZnIpfS5ib2FyZHtncmlkLXRlbXBsYXRlLWNvbHVtbnM6MWZyfS5ncmlke2dyaWQtdGVtcGxhdGUtY29sdW1uczpyZXBlYXQoMiwxZnIpfS5waWxle3BhZGRpbmc6MTJweH0uc3RhY2t7aGVpZ2h0OjgwcHh9fQo8L3N0eWxlPjwvaGVhZD48Ym9keT48bWFpbj4KPGhlYWRlcj48ZGl2PjxoMT5Eb3dubG9hZCBpbiBvcmRpbmU8L2gxPjxwPklsIHJpb3JkaW5vLCBmaWxlIGRvcG8gZmlsZS48L3A+PC9kaXY+PGJ1dHRvbiBpZD0icmVwbGF5Ij5SaXZlZGk8L2J1dHRvbj48L2hlYWRlcj4KPHNlY3Rpb24gY2xhc3M9InN0YXRzIiBhcmlhLWxhYmVsPSJDb250YXRvcmkiPjxkaXYgY2xhc3M9InN0YXQiPjxiIGlkPSJ0b3RhbCI+MDwvYj48c3Bhbj5GaWxlIHNwb3N0YXRpPC9zcGFuPjwvZGl2PjxkaXYgY2xhc3M9InN0YXQiPjxiIGlkPSJwaG90b3MiPjA8L2I+PHNwYW4+Rm90bzwvc3Bhbj48L2Rpdj48ZGl2IGNsYXNzPSJzdGF0Ij48YiBpZD0idmlkZW9zIj4wPC9iPjxzcGFuPlZpZGVvPC9zcGFuPjwvZGl2PjxkaXYgY2xhc3M9InN0YXQiPjxiIGlkPSJmb2xkZXJzIj4wPC9iPjxzcGFuPkNhcnRlbGxlIGNyZWF0ZTwvc3Bhbj48L2Rpdj48ZGl2IGNsYXNzPSJzdGF0Ij48YiBpZD0iZHVwcyI+4oCUPC9iPjxzcGFuPkNvcGllIGR1cGxpY2F0ZSBzcG9zdGF0ZTwvc3Bhbj48L2Rpdj48L3NlY3Rpb24+CjxzZWN0aW9uIGNsYXNzPSJib2FyZCI+PGRpdiBjbGFzcz0icGlsZSIgaWQ9InBpbGUiPjxkaXYgY2xhc3M9InN0YWNrIj48ZGl2IGNsYXNzPSJwYXBlciIgc3R5bGU9Ii0tcjotMTRkZWc7LS14Oi0xMnB4Oy0teTo1cHgiPjwvZGl2PjxkaXYgY2xhc3M9InBhcGVyIiBzdHlsZT0iLS1yOjE1ZGVnOy0teDoxMHB4Oy0teTo0cHgiPjwvZGl2PjxkaXYgY2xhc3M9InBhcGVyIiBzdHlsZT0iLS1yOjBkZWc7LS14OjBweDstLXk6MHB4Ij48L2Rpdj48L2Rpdj48c3Ryb25nIGlkPSJyZW1haW5pbmciPjA8L3N0cm9uZz48c21hbGw+RmlsZSBuZWxsYSBwaWxhPC9zbWFsbD48L2Rpdj48ZGl2IGNsYXNzPSJncmlkIiBpZD0iZ3JpZCI+PC9kaXY+PC9zZWN0aW9uPgo8ZGl2IGNsYXNzPSJwcm9ncmVzcyI+PGRpdiBpZD0iYmFyIj48L2Rpdj48L2Rpdj48ZGl2IGlkPSJzdGF0dXMiIGNsYXNzPSJzdGF0dXMiIGFyaWEtbGl2ZT0icG9saXRlIj48L2Rpdj48ZGl2IGNsYXNzPSJub3RlIiBpZD0ibm90ZSI+PC9kaXY+CjwvbWFpbj48c2NyaXB0Pgpjb25zdCBkYXRhPV9fREFUQV9fO2NvbnN0ICQ9aWQ9PmRvY3VtZW50LmdldEVsZW1lbnRCeUlkKGlkKTtsZXQgdGltZXIscnVuPTAsYW5pbWF0aW9ucz1bXTtjb25zdCBjYXJkcz1uZXcgTWFwKCksbnVtPW5ldyBNYXAoKTtjb25zdCBncmlkPSQoJ2dyaWQnKTtjb25zdCBmbXQ9bj0+bi50b0xvY2FsZVN0cmluZygnaXQtSVQnKTtjb25zdCByZWR1Y2VkPW1hdGNoTWVkaWEoJyhwcmVmZXJzLXJlZHVjZWQtbW90aW9uOiByZWR1Y2UpJykubWF0Y2hlczsKZm9yKGNvbnN0IGMgb2YgZGF0YS5jYXRlZ29yaWVzKXtjb25zdCBkPWRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpO2QuY2xhc3NOYW1lPSdmb2xkZXInO2NvbnN0IGk9ZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7aS5jbGFzc05hbWU9J2ljb24nO2NvbnN0IHRpdGxlPWRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ3N0cm9uZycpO3RpdGxlLnRleHRDb250ZW50PWMubmFtZTtjb25zdCBiPWRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2InKTtiLnRleHRDb250ZW50PScwJztjb25zdCBzPWRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ3NtYWxsJyk7cy50ZXh0Q29udGVudD0nIC8gJytmbXQoYy5jb3VudCkrJyBmaWxlJztkLmFwcGVuZChpLHRpdGxlLGIscyk7Z3JpZC5hcHBlbmRDaGlsZChkKTtjYXJkcy5zZXQoYy5uYW1lLHtkLGJ9KTt9CiQoJ25vdGUnKS50ZXh0Q29udGVudD0nTm9taSBkZWkgZmlsZSBub24gaW5jbHVzaSBuZWxsYSBwYWdpbmEuICcrKGRhdGEuZHVwbGljYXRlcz09PW51bGw/J0R1cGxpY2F0aSBub24gdmVyaWZpY2F0aTogbmVzc3VuIGNvbnRlbnV0byBsZXR0by4nOidDb3BpZSBkdXBsaWNhdGUgdHJvdmF0ZTogJytkYXRhLmR1cGxpY2F0ZXNGb3VuZCsnOyBlcnJvcmkgaGFzaDogJytkYXRhLmhhc2hFcnJvcnMrJy4nKSsnIEZpbGUgZXNjbHVzaTogJytkYXRhLmV4Y2x1ZGVkKyc7IHNwb3N0YW1lbnRpIG5vbiByaXVzY2l0aTogJytkYXRhLmZhaWxlZCsnLic7CmZ1bmN0aW9uIHN0YXJ0KCl7Y2xlYXJJbnRlcnZhbCh0aW1lcik7cnVuKys7Y29uc3QgY3VycmVudD1ydW47Zm9yKGNvbnN0IGEgb2YgYW5pbWF0aW9ucylhLnJlbW92ZSgpO2FuaW1hdGlvbnM9W107bGV0IHF1ZXVlPVtdLGRvbmU9MCxsYXVuY2hlZD0wO2Zvcihjb25zdCBjIG9mIGRhdGEuY2F0ZWdvcmllcyl7bnVtLnNldChjLm5hbWUsMCk7Y2FyZHMuZ2V0KGMubmFtZSkuYi50ZXh0Q29udGVudD0nMCc7Zm9yKGxldCBpPTA7aTxjLmNvdW50O2krKylxdWV1ZS5wdXNoKGMubmFtZSl9Zm9yKGxldCBpPXF1ZXVlLmxlbmd0aC0xO2k+MDtpLS0pe2xldCBqPU1hdGguZmxvb3IoTWF0aC5yYW5kb20oKSooaSsxKSk7W3F1ZXVlW2ldLHF1ZXVlW2pdXT1bcXVldWVbal0scXVldWVbaV1dO31mb3IoY29uc3QgaWQgb2YgWyd0b3RhbCcsJ3Bob3RvcycsJ3ZpZGVvcyddKSQoaWQpLnRleHRDb250ZW50PScwJzskKCdyZW1haW5pbmcnKS50ZXh0Q29udGVudD1mbXQoZGF0YS50b3RhbCk7JCgnZm9sZGVycycpLnRleHRDb250ZW50PWZtdChkYXRhLmZvbGRlcnMpOyQoJ2R1cHMnKS50ZXh0Q29udGVudD1kYXRhLmR1cGxpY2F0ZXM9PT1udWxsPyfigJQnOicwJzskKCdiYXInKS5zdHlsZS53aWR0aD0nMCUnOyQoJ3N0YXR1cycpLnRleHRDb250ZW50PSdTcG9zdGFtZW50aSBpbiBjb3Jzb+KApic7CmZ1bmN0aW9uIGxhbmQobmFtZSl7aWYoY3VycmVudCE9PXJ1bilyZXR1cm47ZG9uZSsrO251bS5zZXQobmFtZSxudW0uZ2V0KG5hbWUpKzEpO2NvbnN0IGM9Y2FyZHMuZ2V0KG5hbWUpO2MuYi50ZXh0Q29udGVudD1mbXQobnVtLmdldChuYW1lKSk7Yy5kLmNsYXNzTGlzdC5hZGQoJ3B1bHNlJyk7c2V0VGltZW91dCgoKT0+Yy5kLmNsYXNzTGlzdC5yZW1vdmUoJ3B1bHNlJyksMjUwKTskKCd0b3RhbCcpLnRleHRDb250ZW50PWZtdChkb25lKTskKCdwaG90b3MnKS50ZXh0Q29udGVudD1mbXQobnVtLmdldCgnRm90bycpfHwwKTskKCd2aWRlb3MnKS50ZXh0Q29udGVudD1mbXQobnVtLmdldCgnVmlkZW8nKXx8MCk7aWYoZGF0YS5kdXBsaWNhdGVzIT09bnVsbCkkKCdkdXBzJykudGV4dENvbnRlbnQ9Zm10KG51bS5nZXQoJ0R1cGxpY2F0aScpfHwwKTskKCdyZW1haW5pbmcnKS50ZXh0Q29udGVudD1mbXQoZGF0YS50b3RhbC1kb25lKTskKCdiYXInKS5zdHlsZS53aWR0aD0oZGF0YS50b3RhbD8xMDAqZG9uZS9kYXRhLnRvdGFsOjEwMCkrJyUnO2lmKGRvbmU9PT1kYXRhLnRvdGFsKSQoJ3N0YXR1cycpLnRleHRDb250ZW50PSdSaW9yZGlubyBjb21wbGV0YXRvOiAnK2ZtdChkb25lKSsnIGZpbGUgc3Bvc3RhdGkuJ30KZnVuY3Rpb24gZmx5KG5hbWUpe2lmKHJlZHVjZWQpe2xhbmQobmFtZSk7cmV0dXJufWxldCBhPWRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpO2EuY2xhc3NOYW1lPSdmbHknO2RvY3VtZW50LmJvZHkuYXBwZW5kQ2hpbGQoYSk7YW5pbWF0aW9ucy5wdXNoKGEpO2NvbnN0IHA9JCgncGlsZScpLmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpLHE9Y2FyZHMuZ2V0KG5hbWUpLmQuZ2V0Qm91bmRpbmdDbGllbnRSZWN0KCk7Y29uc3QgeD1wLmxlZnQrcC53aWR0aC8yLTE4LHk9cC50b3ArNTMseHg9cS5sZWZ0KzIyLHl5PXEudG9wKzI0O2xldCBhbmltPWEuYW5pbWF0ZShbe3RyYW5zZm9ybTondHJhbnNsYXRlKCcreCsncHgsJyt5KydweCkgcm90YXRlKC04ZGVnKSBzY2FsZSgxKScsb3BhY2l0eToxfSx7dHJhbnNmb3JtOid0cmFuc2xhdGUoJysoKHgreHgpLzIpKydweCwnKyhNYXRoLm1pbih5LHl5KS00NSkrJ3B4KSByb3RhdGUoMTNkZWcpIHNjYWxlKC44KScsb3BhY2l0eToxfSx7dHJhbnNmb3JtOid0cmFuc2xhdGUoJyt4eCsncHgsJyt5eSsncHgpIHJvdGF0ZSgwKSBzY2FsZSguMjIpJyxvcGFjaXR5OjB9XSx7ZHVyYXRpb246NTIwLGVhc2luZzonZWFzZS1pbi1vdXQnfSk7YW5pbS5vbmZpbmlzaD0oKT0+e2EucmVtb3ZlKCk7bGFuZChuYW1lKX07fQppZighcXVldWUubGVuZ3RoKXskKCdiYXInKS5zdHlsZS53aWR0aD0nMTAwJSc7JCgnc3RhdHVzJykudGV4dENvbnRlbnQ9J05lc3N1biBmaWxlIHNwb3N0YXRvLic7cmV0dXJufWNvbnN0IGJhdGNoPU1hdGgubWF4KDEsTWF0aC5jZWlsKHF1ZXVlLmxlbmd0aC8xMDApKTt0aW1lcj1zZXRJbnRlcnZhbCgoKT0+e2ZvcihsZXQgaz0wO2s8YmF0Y2gmJmxhdW5jaGVkPHF1ZXVlLmxlbmd0aDtrKyspZmx5KHF1ZXVlW2xhdW5jaGVkKytdKTtpZihsYXVuY2hlZD09PXF1ZXVlLmxlbmd0aCljbGVhckludGVydmFsKHRpbWVyKX0sNzUpO30KJCgncmVwbGF5JykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLHN0YXJ0KTtzdGFydCgpOwo8L3NjcmlwdD48L2JvZHk+PC9odG1sPgoKCg=='

function Get-ApplicationPath([string]$ScriptPath) {
    # PS2EXE does not preserve the normal script path variables. Use its host executable.
    if (-not [string]::IsNullOrWhiteSpace($ScriptPath) -and
        [IO.Path]::GetExtension($ScriptPath) -ieq '.ps1') {
        return [IO.Path]::GetFullPath($ScriptPath)
    }
    $process = [Diagnostics.Process]::GetCurrentProcess()
    try { return [IO.Path]::GetFullPath($process.MainModule.FileName) }
    finally { $process.Dispose() }
}
$applicationPath = if ($UiContext -and $UiContext.ApplicationPath) { [IO.Path]::GetFullPath([string]$UiContext.ApplicationPath) } else { Get-ApplicationPath $PSCommandPath }
$applicationDirectory = [IO.Path]::GetDirectoryName($applicationPath).TrimEnd('\')
$isPackaged = [IO.Path]::GetExtension($applicationPath) -ieq '.exe'

function Resolve-Root([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Root must be a real directory, not a link.'
    }
    $full = [IO.Path]::GetFullPath($item.FullName)
    $base = [IO.Path]::GetPathRoot($full)
    if ($full.TrimEnd('\') -eq $base.TrimEnd('\')) { throw 'Drive roots are not supported.' }
    return $full.TrimEnd('\')
}
function Full([string]$Path) { return [IO.Path]::GetFullPath($Path) }
function Is-DirectChild([string]$Path,[string]$Parent) {
    return ([IO.Path]::GetDirectoryName((Full $Path)) -eq $Parent)
}
function Is-RealFile($Item) {
    return (-not $Item.PSIsContainer -and -not ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint))
}
function Get-FreePath([string]$Folder,[string]$Name,[switch]$Directory) {
    $candidate = Join-Path $Folder $Name
    if ($Directory) { $stem = $Name; $ext = '' }
    else { $stem = [IO.Path]::GetFileNameWithoutExtension($Name); $ext = [IO.Path]::GetExtension($Name) }
    $n = 2
    while (Test-Path -LiteralPath $candidate) {
        $candidate = Join-Path $Folder ('{0} ({1}){2}' -f $stem,$n,$ext)
        $n++
    }
    return $candidate
}
function Open-NewLog([string]$Path) {
    $stream = [IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    try { return (New-Object IO.StreamWriter($stream,(New-Object Text.UTF8Encoding($false)))) }
    catch { $stream.Dispose(); throw }
}
function Write-Record($Writer,$Entry) {
    $Writer.WriteLine(($Entry | ConvertTo-Json -Compress -Depth 8))
    $Writer.Flush()
    $Writer.BaseStream.Flush($true)
}
function Read-Records([string]$Path) {
    return @(Get-Content -LiteralPath $Path -Encoding UTF8 | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
}
function New-TextFile([string]$Path,[string]$Content) {
    $s = [IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    try { $bytes = [Text.Encoding]::UTF8.GetBytes($Content); $s.Write($bytes,0,$bytes.Length) }
    finally { $s.Dispose() }
}
function Report-Status([string]$Message) {
    if ($UiContext -and $UiContext.Message) { $cb = $UiContext.Message; $null = & $cb $Message 'info' }
    else { Write-Host $Message }
}
function Report-Warning([string]$Message) {
    if ($UiContext -and $UiContext.Message) { $cb = $UiContext.Message; $null = & $cb $Message 'warning' }
    else { Write-Warning $Message }
}
function Publish-Plan($Summary,$Rows) {
    if ($UiContext -and $UiContext.Plan) { $cb = $UiContext.Plan; $null = & $cb $Summary $Rows }
    else { $Rows | Format-Table Name,Count -AutoSize | Out-Host }
}
function Publish-Progress([string]$Phase,[int]$Current,[int]$Total) {
    if ($UiContext -and $UiContext.Progress) { $cb = $UiContext.Progress; $null = & $cb $Phase $Current $Total }
}
function Publish-Result($Result) {
    if ($UiContext -and $UiContext.Result) { $cb = $UiContext.Result; $null = & $cb $Result }
}
function Confirm-Action([string]$Prompt) {
    if ($UiContext -and $UiContext.Confirm) { $cb = $UiContext.Confirm; return [bool](& $cb $Prompt) }
    if ($Yes) { return $true }
    return ((Read-Host $Prompt) -ceq 'VIA')
}
function Test-Snapshot($File,$Entry) {
    return ($File.Length -eq [long]$Entry.length -and $File.LastWriteTimeUtc.Ticks.ToString() -eq [string]$Entry.writeTicks)
}
function Assert-Category([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name) -or $Name -match '[<>:"/\\|?*\x00-\x1f]' -or
        $Name -match '[. ]$' -or $Name -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)' -or
        $Name -eq $dupCategory -or $Name -eq $otherCategory) { throw ('Invalid or reserved category: ' + $Name) }
}
function Invoke-Undo {
    $log = Get-Item -LiteralPath $LogPath -Force
    if (-not (Is-RealFile $log)) { throw 'Log must be a real file.' }
    $root = Resolve-Root $log.DirectoryName
    $events = @(Read-Records $log.FullName)
    $start = @($events | Where-Object event -eq 'start')
    if ($start.Count -ne 1 -or (Full $start[0].root) -ne $root) { throw 'Log does not belong to this directory.' }
    $folders = @{}
    foreach ($f in @($events | Where-Object event -eq 'folder_created')) {
        if (-not (Is-DirectChild $f.path $root)) { throw 'Unsafe directory in log.' }
        $folders[(Full $f.path)] = $true
    }
    $entries = @($events | Where-Object event -eq 'moved')
    [array]::Reverse($entries)
    $plan = @()
    $conflicts = 0
    $checked = 0
    foreach ($e in $entries) {
        Publish-Progress 'Checking restore entries' $checked $entries.Count
        $checked++
        $original = Full $e.from; $current = Full $e.to
        $parent = [IO.Path]::GetDirectoryName($current)
        if (-not (Is-DirectChild $original $root) -or -not $folders.ContainsKey($parent)) { throw 'Unsafe move entry in log.' }
        if (Test-Path -LiteralPath $original) { Report-Warning ('Original path occupied: ' + $original); $conflicts++; continue }
        if (-not (Test-Path -LiteralPath $current -PathType Leaf)) { Report-Warning ('Moved file missing: ' + $current); $conflicts++; continue }
        $dir = Get-Item -LiteralPath $parent -Force
        $file = Get-Item -LiteralPath $current -Force
        if (($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Is-RealFile $file)) { Report-Warning 'Link skipped.'; $conflicts++; continue }
        $hasSnapshot = ($null -ne $e.length -and $null -ne $e.writeTicks)
        if (-not $hasSnapshot -and -not $AllowLegacyUndo) { Report-Warning 'Legacy entry without metadata. Use -AllowLegacyUndo only after checking paths.'; $conflicts++; continue }
        if ($hasSnapshot -and -not (Test-Snapshot $file $e)) { Report-Warning ('File metadata changed: ' + $current); $conflicts++; continue }
        $plan += $e
    }
    Report-Status ('Undo plan: {0} restorable, {1} skipped. Only logged completed moves are restored.' -f $plan.Count,$conflicts)
    $summary = [pscustomobject]@{Mode='Undo';Total=$entries.Count;Planned=$plan.Count;Excluded=$conflicts;Duplicates=$null;HashErrors=0}
    $rows = @([pscustomobject]@{Name='Ripristinabili / Restorable';Count=$plan.Count},[pscustomobject]@{Name='Saltati / Skipped';Count=$conflicts})
    Publish-Plan $summary $rows
    Publish-Progress 'Restore plan ready' $entries.Count $entries.Count
    if ($DryRun -or $plan.Count -eq 0) {
        Publish-Result ([pscustomobject]@{Mode='Undo';Outcome=$(if ($DryRun) {'Preview'} else {'NoFiles'});Restored=0;Failed=0;Skipped=$conflicts;LogPath=$null;ReportPath=$null})
        return
    }
    if (-not (Confirm-Action 'Type VIA to restore')) {
        Report-Status 'Cancelled. No changes.'
        Publish-Result ([pscustomobject]@{Mode='Undo';Outcome='Cancelled';Restored=0;Failed=0;Skipped=$conflicts;LogPath=$null;ReportPath=$null})
        return
    }
    $undoLog = Get-FreePath $root '_organize-undo-log.txt'
    $w = Open-NewLog $undoLog
    $restored = 0; $failed = 0
    try {
        Write-Record $w @{event='undo_start';root=$root;sourceLog=$log.FullName;date=(Get-Date -Format o)}
        $index = 0
        foreach ($e in $plan) {
            Publish-Progress 'Restoring files' $index $plan.Count
            $index++
            $from = Full $e.to; $to = Full $e.from
            Write-Record $w @{event='undo_planned';from=$from;to=$to}
            try {
                $dir = Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($from)) -Force
                $file = Get-Item -LiteralPath $from -Force
                if (($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Is-RealFile $file)) { throw 'Unsafe source.' }
                if ($null -ne $e.length -and $null -ne $e.writeTicks -and -not (Test-Snapshot $file $e)) { throw 'File metadata changed.' }
                [IO.File]::Move($from,$to)
            } catch {
                $failed++; Write-Record $w @{event='undo_failed';from=$from;to=$to;error=$_.Exception.Message}; continue
            }
            $restored++; Write-Record $w @{event='restored';from=$from;to=$to}
        }
        Write-Record $w @{event='undo_finish';restored=$restored;failed=$failed;skipped=$conflicts}
    } finally { $w.Dispose() }
    Report-Status ('Restored: {0}; failed: {1}; skipped: {2}. Folders and logs retained.' -f $restored,$failed,$conflicts)
    Report-Status ('Undo log: ' + $undoLog)
    Publish-Progress 'Restore complete' $plan.Count $plan.Count
    Publish-Result ([pscustomobject]@{Mode='Undo';Outcome='Completed';Restored=$restored;Failed=$failed;Skipped=$conflicts;LogPath=$undoLog;ReportPath=$null})
}
if ($Undo) { Invoke-Undo; return }

# Select a folder if no path was provided. The packaged CLI also uses this branch.
$folderWasSelectedGraphically = -not $PSBoundParameters.ContainsKey('DownloadPath')
if ($folderWasSelectedGraphically) {

    Add-Type -AssemblyName System.Windows.Forms

    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog

    $dialog.Description = "Seleziona la cartella da organizzare"
    $dialog.SelectedPath = Join-Path $env:USERPROFILE "Downloads"
    $dialog.ShowNewFolderButton = $false

    try {
        $result = $dialog.ShowDialog()

        if ($result -ne [System.Windows.Forms.DialogResult]::OK) {
            Report-Status "Operazione annullata."
            return
        }

        $DownloadPath = $dialog.SelectedPath
    }
    finally {
        $dialog.Dispose()
    }
}

$root = Resolve-Root $DownloadPath

# Protect the application directory for both the script and the compiled executable.
if ($root -eq $applicationDirectory) {
    throw "Non puoi organizzare la cartella contenente il programma."
}
$logPath = Join-Path $root $logName
if (-not $DryRun -and (Test-Path -LiteralPath $logPath)) { throw 'A log already exists. Archive it outside this directory before a new run.' }

$types = [ordered]@{
    'Foto' = 'png jpg jpeg heic webp gif svg'
    'Video' = 'mp4 mov webm'
    'PDF' = 'pdf'
    'Documenti' = 'docx doc pages txt md rtf'
    'Fogli di calcolo' = 'xlsx xls csv numbers'
    'Presentazioni' = 'pptx key'
    'Audio' = 'mp3 m4a wav'
    'Archivi' = 'zip rar'
    'App e programmi di installazione' = 'dmg pkg exe'
    'Codice e dati' = 'html json srt vtt'
}
$lookup = @{}
foreach ($key in $types.Keys) { foreach ($ext in ($types[$key] -split ' ')) { $lookup[$ext] = $key } }
$configFile = $null
if ($ConfigPath) {
    $cfg = Get-Item -LiteralPath $ConfigPath -Force
    if (-not (Is-RealFile $cfg)) { throw 'Configuration must be a real file.' }
    $configFile = $cfg.FullName
    $config = Get-Content -LiteralPath $configFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($null -eq $config.categories) { throw 'Configuration must contain categories.' }
    # Custom categories override default extension assignments; duplicates are rejected.
    $custom = @{}
    foreach ($p in $config.categories.PSObject.Properties) {
        Assert-Category $p.Name
        if ($p.Value -isnot [array] -or $p.Value.Count -eq 0) { throw 'Category values must be nonempty extension arrays.' }
        foreach ($value in $p.Value) {
            if ($value -isnot [string] -or $value -notmatch '^\.?[a-zA-Z0-9][a-zA-Z0-9_-]*$') { throw 'Invalid extension.' }
            $ext = $value.TrimStart('.').ToLowerInvariant()
            if ($custom.ContainsKey($ext)) { throw ('Duplicate configuration extension: ' + $ext) }
            $custom[$ext] = $p.Name
        }
    }
    foreach ($ext in $custom.Keys) { $lookup[$ext] = $custom[$ext] }
}
$scriptFile = $applicationPath
Publish-Progress 'Scanning folder' 0 0
$all = @(Get-ChildItem -LiteralPath $root -File -Force)
$skipped = @($all | Where-Object {
    $_.Name -eq 'desktop.ini' -or $_.Name -like '~$*' -or $_.Name -like '_organize-log*.txt' -or
    $_.Name -like '_organize-undo-log*.txt' -or $_.Name -like 'Download-organizzati*.html' -or
    $_.FullName -eq $scriptFile -or $_.FullName -eq $configFile -or
    ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
})
$files = @($all | Where-Object { $_.FullName -notin @($skipped | ForEach-Object FullName) })
$dups = @{}
$hashErrors = 0
if ($FindDuplicates) {
    # Only equal-length groups can contain exact duplicates.
    $candidateGroups = @($files | Group-Object Length | Where-Object Count -gt 1)
    $candidateCount = 0
    foreach ($g in $candidateGroups) { $candidateCount += $g.Count }
    $hashed = 0
    foreach ($g in $candidateGroups) {
        $hashes = @()
        foreach ($f in $g.Group) {
            Publish-Progress 'Checking SHA-256 candidates' $hashed $candidateCount
            $hashed++
            try {
                $before = Get-Item -LiteralPath $f.FullName -Force
                if (-not (Is-RealFile $before) -or $before.Length -ne $f.Length -or $before.LastWriteTimeUtc.Ticks -ne $f.LastWriteTimeUtc.Ticks) { throw 'File changed before hashing.' }
                $hash = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
                $after = Get-Item -LiteralPath $f.FullName -Force
                if ($after.Length -ne $before.Length -or $after.LastWriteTimeUtc.Ticks -ne $before.LastWriteTimeUtc.Ticks) { throw 'File changed during hashing.' }
                $hashes += [pscustomobject]@{File=$f;Hash=$hash}
            } catch { $hashErrors++; Report-Warning ('Hash unavailable: ' + $f.Name) }
        }
        foreach ($same in @($hashes | Group-Object Hash | Where-Object Count -gt 1)) {
            # Prefer unsuffixed names, then the oldest creation time, then name.
            $ordered = @($same.Group | Sort-Object @{Expression={if ($_.File.BaseName -match '\s*\(\d+\)$') {1} else {0}}},@{Expression={$_.File.CreationTimeUtc}},@{Expression={$_.File.Name}})
            $original = $ordered[0].File.FullName
            foreach ($copy in @($ordered | Select-Object -Skip 1)) { $dups[$copy.File.FullName] = $original }
        }
    }
}
$plan = @($files | ForEach-Object {
    $ext = $_.Extension.TrimStart('.').ToLowerInvariant()
    $category = $otherCategory
    if ($lookup.ContainsKey($ext)) { $category = $lookup[$ext] }
    $original = $null
    if ($dups.ContainsKey($_.FullName)) { $category = $dupCategory; $original = $dups[$_.FullName] }
    [pscustomobject]@{File=$_;Category=$category;Original=$original}
})
Report-Status ('Found: {0}; to organize: {1}; excluded: {2}' -f $all.Count,$plan.Count,$skipped.Count)
$rows = @($plan | Group-Object Category | Sort-Object Name | ForEach-Object { [pscustomobject]@{Name=$_.Name;Count=$_.Count} })
$summary = [pscustomobject]@{Mode='Organize';Total=$all.Count;Planned=$plan.Count;Excluded=$skipped.Count;Duplicates=$(if ($FindDuplicates) {$dups.Count} else {$null});HashErrors=$hashErrors}
Publish-Plan $summary $rows
Publish-Progress 'Plan ready' $plan.Count $plan.Count
if ($FindDuplicates) { Report-Status ('SHA256 duplicate copies: {0}; hash failures: {1}' -f $dups.Count,$hashErrors) }
else { Report-Status 'Duplicates not verified (no content read).' }
if ($DryRun -or $plan.Count -eq 0) {
    if ($DryRun) { Report-Status 'Dry run. No files, folders, logs or reports created.' } else { Report-Status 'No files to organize.' }
    Publish-Result ([pscustomobject]@{Mode='Organize';Outcome=$(if ($DryRun) {'Preview'} else {'NoFiles'});Moved=0;Failed=0;Excluded=$skipped.Count;LogPath=$null;ReportPath=$null})
    return
}
# Decode and validate the embedded report before writing the log or moving any file.
$reportTemplate = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($embeddedReportBase64))
if (-not $reportTemplate.Contains('__DATA__')) { throw 'Invalid embedded report template.' }
if (-not (Confirm-Action 'Type VIA to confirm')) {
    Report-Status 'Cancelled. No changes.'
    Publish-Result ([pscustomobject]@{Mode='Organize';Outcome='Cancelled';Moved=0;Failed=0;Excluded=$skipped.Count;LogPath=$null;ReportPath=$null})
    return
}

$w = Open-NewLog $logPath
$destinations = @{}
$completed = @{}
# File moves are journaled before and after the operation.
try {
    Write-Record $w @{event='start';version=$organizerVersion;root=$root;date=(Get-Date -Format o);duplicatesVerified=[bool]$FindDuplicates;duplicateCopies=$dups.Count;hashErrors=$hashErrors;excluded=$skipped.Count}
    Publish-Progress 'Creating category folders' 0 0
    foreach ($group in @($plan | Group-Object Category | Sort-Object Name)) {
        $category = $group.Name
        $folder = Get-FreePath $root $category -Directory
        if (-not (Is-DirectChild $folder $root)) { throw 'Unsafe destination directory.' }
        Write-Record $w @{event='folder_planned';category=$category;path=$folder}
        # New-Item without -Force fails if another process created this folder.
        New-Item -Path $folder -ItemType Directory -ErrorAction Stop | Out-Null
        Write-Record $w @{event='folder_created';category=$category;path=$folder}
        $destinations[$category] = $folder
    }
    # Originals and non-duplicates move before copies.
    $index = 0
    foreach ($item in @($plan | Sort-Object @{Expression={if ($_.Category -eq $dupCategory) {1} else {0}}})) {
        Publish-Progress 'Moving files' $index $plan.Count
        $index++
        $source = $item.File.FullName; $category = $item.Category; $folder = $destinations[$category]
        if (-not (Is-DirectChild $source $root)) { throw 'Unsafe source.' }
        $dest = Get-FreePath $folder $item.File.Name
        $snapshot = @{length=$item.File.Length;writeTicks=$item.File.LastWriteTimeUtc.Ticks.ToString()}
        Write-Record $w @{event='move_planned';category=$category;from=$source;to=$dest;length=$snapshot.length;writeTicks=$snapshot.writeTicks;duplicateOf=$item.Original}
        try {
            # Recheck source metadata and destination directory immediately before moving.
            $dir = Get-Item -LiteralPath $folder -Force
            $file = Get-Item -LiteralPath $source -Force
            if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Is-RealFile $file) -or -not (Test-Snapshot $file $snapshot)) { throw 'Source changed or unsafe path.' }
            if ($item.Original -and -not $completed.ContainsKey($item.Original)) { throw 'Original was not moved successfully; copy left in place.' }
            [IO.File]::Move($source,$dest) # Never overwrites an existing file.
        } catch { Write-Record $w @{event='move_failed';category=$category;from=$source;to=$dest;error=$_.Exception.Message}; continue }
        Write-Record $w @{event='moved';category=$category;from=$source;to=$dest;length=$snapshot.length;writeTicks=$snapshot.writeTicks;duplicateOf=$item.Original}
        $completed[$source] = $dest
    }
    Write-Record $w @{event='finish';date=(Get-Date -Format o)}
} finally { $w.Dispose() }

Publish-Progress 'Writing the anonymous report' $plan.Count $plan.Count
# Read only the generated log; the HTML never receives filenames or paths.
$events = @(Read-Records $logPath)
$moved = @($events | Where-Object event -eq 'moved')
$created = @($events | Where-Object event -eq 'folder_created')
$failed = @($events | Where-Object event -eq 'move_failed')
$categories = @($created | ForEach-Object {
    $cat = $_.category
    [pscustomobject]@{name=$cat;count=@($moved | Where-Object category -eq $cat).Count}
})
$dupCount = $null
if ($FindDuplicates) { $dupCount = @($moved | Where-Object category -eq $dupCategory).Count }
$data = [ordered]@{total=$moved.Count;folders=$created.Count;photos=@($moved | Where-Object category -eq 'Foto').Count;videos=@($moved | Where-Object category -eq 'Video').Count;duplicates=$dupCount;duplicatesFound=($(if ($FindDuplicates) {$dups.Count} else {$null}));hashErrors=$hashErrors;failed=$failed.Count;excluded=$skipped.Count;categories=$categories}
$json = ConvertTo-Json -InputObject $data -Depth 5 -Compress
# Escape HTML parser-sensitive characters in custom category labels.
$json = $json.Replace('<','\u003c').Replace('>','\u003e').Replace('&','\u0026')
$html = $reportTemplate.Replace('__DATA__',$json)
$page = Get-FreePath $root $reportName
New-TextFile $page $html
Report-Status ('Moved: {0}; folders: {1}; failures: {2}; excluded: {3}.' -f $moved.Count,$created.Count,$failed.Count,$skipped.Count)
Report-Status ('Log: ' + $logPath)
Report-Status ('Animation: ' + $page)
Publish-Progress 'Organization complete' $plan.Count $plan.Count
Publish-Result ([pscustomobject]@{Mode='Organize';Outcome='Completed';Moved=$moved.Count;Failed=$failed.Count;Excluded=$skipped.Count;Folders=$created.Count;Duplicates=$dupCount;LogPath=$logPath;ReportPath=$page})
if (-not $NoOpen -and -not $Yes) { Start-Process -FilePath $page }
# Double-click launches a console executable; keep its final summary visible.
if ($isPackaged -and $folderWasSelectedGraphically -and -not $Yes -and -not $UiContext) {
    $null = Read-Host 'Press Enter to close'
}

