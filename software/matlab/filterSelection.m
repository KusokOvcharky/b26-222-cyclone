function [T,best] = filterSelection(branches,Q,rangeUm,dUm,cfg)
% По умолчанию одна ветвь D60. Для двух ветвей после объединения один фильтр.
% Q — общий расход, м³/мин. rangeUm — диапазон фракций в уносе.
if nargin<1, branches=1; end
if nargin<2, Q=.70; end
if nargin<3, rangeUm=[1 5]; end
if nargin<4, dUm=107; end
if nargin<5, cfg=Cyclone('config'); end
validateattributes(branches,{'numeric'},{'integer','positive','scalar','finite'});
validateattributes(rangeUm,{'numeric'},{'real','positive','finite','numel',2});
validateattributes(dUm,{'numeric'},{'real','positive','finite','scalar'});
assert(rangeUm(1)<=rangeUm(2),'Проверьте границы диапазона уноса.');
c = caseCN15(cfg,Q/branches,dUm,600);
T = filterList();
T(T.K==0,:) = [];
n = height(T);
T.branches = repmat(branches,n,1);
T.D_mm = repmat(cfg.D*1000,n,1);
T.Qtotal_m3min = repmat(Q,n,1);
T.Qbranch_m3min = repmat(Q/branches,n,1);
T.cyclone_Pa = repmat(c.cyclonePa,n,1);
T.filter_Pa = cfg.rho*T.K*(Q/60)^2;
T.total_Pa = T.cyclone_Pa+T.filter_Pa;
% A*Q^4+B*Q^2=530. Положительный корень, без потери точности.
A = c.cyclonePa/Q^4;
B = cfg.rho*T.K/3600;
T.Qmax_m3min = sqrt(1060./(B+sqrt(B.^2+4*A*530)));
T.d50_um = repmat(c.d50_um,n,1);
T.dMean_um = repmat(dUm,n,1);
T.eta8_pct = repmat(c.eta8_pct,n,1);
T.covers = T.dMin<=rangeUm(1) & T.dMax>=rangeUm(2);
T.hydraulicOK = Q>=.70 & T.total_Pa<=530;
T.pass = T.covers & T.hydraulicOK;
T = sortrows(T,{'pass','covers','hours','total_Pa'},{'descend','descend','descend','ascend'});
best = T(find(T.pass,1),:);
end
