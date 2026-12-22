function verifyCase()
[a,single] = filterSelection();
[~,pair] = filterSelection(2);
assert(height(a)==12 && isempty(single) && all(a.Qmax_m3min<.523));
assert(pair.K==296.9 && pair.hours==37 && abs(pair.total_Pa-106.75108178)<1e-6);
assert(abs(pair.eta8_pct-97.96284238)<1e-6);
[~,low]=filterSelection(2,.69);
[~,wide]=filterSelection(2,.70,[1 10]);
assert(isempty(low) && wide.K==336.4);
for D=[60 70 75]
    cfg=Cyclone('config',struct('Dmm',D,'Q',.70));
    assert(cfg.modelVersion>=2 && abs(cfg.Q_SI-7/600)<1e-12 && cfg.D==D/1000);
    [a,chosen]=filterSelection(1,.70,[1 5],107,cfg);
    assert(all(a.D_mm==D) && isempty(chosen)==(D==60));
    assert(abs(a.cyclone_Pa(1)-1707.241291*(60/D)^8)<.001);
    assert(abs(a.filter_Pa(a.K==415.6)-.06788133333333)<1e-10);
end
r=cycloneResult(fullfile(fileparts(mfilename('fullpath')),'runs','D060_Q150_20261209_164930_coarse'));
assert(abs(r.staticDropPa-2795.9541)<.001 && abs(r.stagnationDropPa-3718.9382)<.001);
assert(abs(r.filterAtFlowPa-.11192186)<1e-7 && abs(r.filterPa-.21367469)<1e-7);
assert(~r.staticOK && ~r.stagnationOK && ~r.formPressureOK && r.flowOK);
for d=[2 107 500]
    b=coffeeParticles(r,d/2000,'coffee',12,.2);
    assert(height(b.particles)==12);
    if d==2
        out=coffeeExport(b);
        assert(all(out.stagnationDrop_Pa==r.stagnationDropPa & out.staticDrop_Pa==r.staticDropPa));
        assert(b.efficiency.complete && abs(b.efficiency.eta10_pct-200/3)<1e-6);
        assert(isnan(b.efficiency.finalSystem_pct) && abs(b.efficiency.systemMax_pct-100)<1e-8);
        for pct=[0 50 85 90 100]
            [p,e]=particleResults(b,pct);
            assert(abs(e.finalSystem_pct-(200+pct)/3)<1e-8);
            assert(abs(e.filterGain_pp-pct/3)<1e-8);
            assert(abs(sum(p.filterCapturedExpected_mg+p.filterPassedExpected_mg)-e.filterContact_mg)<1e-15);
        end
    elseif d==107
        assert(b.efficiency.inFlow==12 && isnan(b.efficiency.finalMassEfficiency_pct));
        assert(isnan(b.efficiency.finalSystem_pct) && b.efficiency.filterGain_pp==0);
    end
    assert(isnan(b.efficiency.secondaryEfficiency_pct));
end
disp('CASE OK');
end
