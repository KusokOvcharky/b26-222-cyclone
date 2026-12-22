function [flows,markers] = verifyCN15()
% Независимые проверки интерполяции, пересечения граней и транспорта.
r = cycloneResult(fullfile(fileparts(mfilename('fullpath')),'runs','D060_Q150_20261209_164930_coarse'));
assert(r.cfg.Dmm==60 && abs(r.balanceQ)<1e-5 && ~isempty(r.phi));
m = coffeeMesh(r);
A = -3*m.tetVolume.*m.g0;   % вектор площади основания наружу
f = m.T(:,2:4);
avg = (m.U(f(:,1),:)+m.U(f(:,2),:)+m.U(f(:,3),:))/3;
q0 = sum(A.*avg,2);
q1 = sum(A.*(m.flowCentre+m.slope.*(m.centre-m.P(m.T(:,1),:))/3),2);
assert(max(abs(q1-m.triFlow))<1e-12,'Поле и потоки phi не согласованы.');
sections = [m.tag==1 m.tag==2 m.tag==3 m.section==1&A(:,3)>0 ...
    m.section==2&A(:,3)>0 m.tag==5];
sections = double(sections);
sections(:,1)=-sections(:,1);
names = ["inlet";"motor";"dust";"pipeEntry";"boxEntry";"filter"];
flows = table(names,60*sections'*q0,60*sections'*q1,60*sections'*m.triFlow, ...
    'VariableNames',{'section','nodal_m3min','RT0_m3min','phi_m3min'});
assert(abs(flows.RT0_m3min(5)-r.pipeQ)<1e-8);
disp(flows);

% Выход и возврат за один шаг. Прямая хорда не пересекает границу.
G = [eye(3);-ones(1,3)];
[h,face,x,v] = coffeeStep([.01 .3 .3 .39],G,[-1 0 0],[1 0 0],.1,.18);
assert(face==1 && h<.1*log(2) && abs(x(1)+.01)<1e-11 && v(1)<0);
[h,face,x,v] = coffeeStep([.25 .25 .25 .25],G,[1 0 0],[1 0 0],.01,.5);
assert(face==4 && abs(h-.25)<1e-12 && x(1)==h && v(1)==1);

% Маркеры без инерции идут по линиям тока до попадания в короб или вниз.
% Доля первых прохождений проверяется отдельно от чистого потока phi.
N = 512;
inlet = unique(r.mesh.f(r.mesh.patch.inlet,:));
pMin = min(r.mesh.v(inlet,:),[],1);
pMax = max(r.mesh.v(inlet,:),[],1);
seq = (1:N)';
uv = mod([seq*(sqrt(5)-1)/2 seq*(sqrt(2)-1)]+[.14 .27],1);
start = [repmat(pMax(1)-1e-8*r.cfg.D,N,1) pMin(2:3)+uv.*(pMax(2:3)-pMin(2:3))];
ids = pointLocation(m.tr,start);
state = zeros(N,1);
for i=1:N
    pos = start(i,:); tet = ids(i);
    for j=1:20000
        g = [m.g0(tet,:);m.g1(tet,:);m.g2(tet,:);m.g3(tet,:)];
        weights = (pos-m.P(m.T(tet,1),:))*g';
        weights(1) = weights(1)+1;
        u = m.flowCentre(tet,:)+m.slope(tet)*(pos-m.centre(tet,:));
        % Траектория RT0 внутри тетраэдра прямолинейна.
        direction = u/max(norm(u),eps);
        [s,side,hit] = faceStep(weights,direction,g);
        if ~hit, break; end
        if side==1 && m.section(tet)==2 && u(3)>0
            state(i) = 1; break
        elseif side==1 && m.tag(tet)==3
            state(i) = 2; break
        end
        tet = m.adj(tet,side);
        assert(isfinite(tet),'Маркер пересёк непроницаемую стенку.');
        pos = pos+s*direction;
        pos = pos+1e-9*(m.centre(tet,:)-pos);
    end
end
markers = table(N,nnz(state==1),nnz(state==2),nnz(state==0),mean(state==1),r.pipeQ/r.inletQ, ...
    'VariableNames',{'N','box','dust','unfinished','fractionBox','flowShare'});
disp(markers);
assert(markers.unfinished<.02*N && abs(markers.fractionBox-markers.flowShare)<.08, ...
    'Проверьте перенос безынерционных маркеров и обратный ток на сечениях.');
b = coffeeParticles(r,.001,'coffee',12,.2);
assert(any(isfinite(b.boxEntry_s)) && any(b.status=="пылевыпуск"));
assert(all(isnan(b.boxEntry_s) | b.pipeEntry_s<=b.boxEntry_s));
for i=1:numel(b.status)
    assert(max(abs(b.path_m{i}(b.pathEnd{i},:)-b.xyz_m(:,:,i)),[],'all')<1e-8);
end
a = coffeeParticles(r,.0025,'coffee',4,.06,dispersion=true,seed=60);
c = coffeeParticles(r,.0025,'coffee',4,.06,dispersion=true,seed=60);
assert(isequal(a.xyz_m,c.xyz_m),'Повтор с тем же seed не совпал.');
disp('CN15: OK');
end
