function out = coffeeExport(b)
% Итоги порции повторяются в каждой строке с суффиксом batch.
[out,e]=particleResults(b);
n=height(out);
out.Qin_m3min=repmat(b.airConfig.Q,n,1);
out.D_mm=repmat(b.airConfig.Dmm,n,1);
out.eta8_batch_pct=repmat(e.eta8_pct,n,1);
out.eta10_batch_pct=repmat(e.eta10_pct,n,1);
out.inFlow_batch=repmat(e.inFlow,n,1);
out.screen_batch_pct=repmat(e.screen_pct,n,1);
out.filterEfficiency_pct=repmat(e.secondaryEfficiency_pct,n,1);
out.filterGain_batch_pp=repmat(e.filterGain_pp,n,1);
out.systemMin_batch_pct=repmat(e.systemMin_pct,n,1);
out.systemMax_batch_pct=repmat(e.systemMax_pct,n,1);
out.systemToDate_batch_pct=repmat(e.systemToDate_pct,n,1);
out.finalSystem_batch_pct=repmat(e.finalSystem_pct,n,1);
if isfield(b.airConfig,'filterName'), out.filterName=repmat(string(b.airConfig.filterName),n,1); end
if isfield(b,'airSummary')
    out.filterPa=repmat(b.airSummary.filterPa,n,1);
    out.totalPa=repmat(b.airSummary.totalPa,n,1);
    out.staticDrop_Pa=out.totalPa;
    if isfield(b.airSummary,'stagnationDropPa')
        out.stagnationDrop_Pa=repmat(b.airSummary.stagnationDropPa,n,1);
    end
    out.motorQ_m3min=repmat(b.airSummary.motorQ,n,1);
end
end
