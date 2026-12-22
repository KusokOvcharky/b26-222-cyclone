function verifyFilterMesh(folder)
% Без аргументов проверяет сетку во временной папке. С папкой — готовое поле v2.
if nargin==0
    folder=tempname();
    mkdir(folder);
    cleanup=onCleanup(@()rmdir(folder,'s'));
    cfg=Cyclone('config',struct('Q',.70));
    cycloneMesh(folder,cfg);
    m=readPolyMesh(folder);
else
    r=cycloneResult(folder);
    cfg=r.cfg;
    m=r.mesh;
    assert(cfg.modelVersion>=2,'Выберите новое поле с равновеликими гранями.');
    assert(abs(r.filterPa-r.filterAtFlowPa)<1e-6+1e-4*abs(r.filterAtFlowPa), ...
        'Скачок давления расходится с ρKQф|Qф|. Проверьте сходимость итераций.');
end
a=m.area(m.patch.filterFront);
assert(max(abs(a/mean(a)-1))<1e-9);
assert(abs(sum(a)-prod(cfg.boxRatio(2:3))*cfg.D^2)<1e-12);
% Заведомо неравномерный поток с локальным возвратом воздуха.
phi=linspace(-1,3,numel(a))';
phi=cfg.Q_SI*phi/sum(phi);
u=mean(phi./a);
assert(abs(u-sum(phi)/sum(a))<1e-9);
disp('FILTER MESH OK');
end
