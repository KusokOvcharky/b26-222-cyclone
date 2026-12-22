function mesh = coffeeFlux(mesh,flow,U,V)
% Поле Равьяра–Тома RT0. На наружных гранях ячейки заданы потоки
% OpenFOAM, на внутренних треугольниках требуется непрерывная нормальная
% скорость. В каждом тетраэдре оставляем дивергенцию исходной ячейки.
id = mesh.cellId;
nt = numel(id);
q = zeros(nt,4);
A = -3*V.*mesh.g0;
area = vecnorm(A,2,2);
half = nt/2;
areaQuad = area(1:half)+area(half+1:end);
q(:,1) = repmat(flow./areaQuad,2,1).*area;
div = accumarray(id,q(:,1))./accumarray(id,V);

% Начальное приближение потоков между тетраэдрами одной ячейки.
% Подбираем потоки с минимальным интегралом |u_RT0-U_cell|^2 по объёму.
for k=2:4
    g = mesh.(sprintf('g%d',k-1));
    q(:,k) = -3*V.*sum(g.*U(id,:),2);
end
[j,s] = find(mesh.adj(:,2:4)>(1:nt)');
idx = sub2ind([nt 4],j,s+1);
l = mesh.adj(idx);
assert(all(isfinite(l)) && all(id(j)==id(l)) && 2*numel(j)==3*nt, ...
    'Нарушена связность тетраэдров внутри ячейки.');
other = zeros(size(l));
for k=2:4
    matched = mesh.adj(l,k)==j;
    other(matched) = l(matched)+(k-1)*nt;
end
assert(all(other>0),'Не найдена парная грань тетраэдра.');
% B переводит поправки к потокам в изменения скорости с весом sqrt(V).
ne = numel(j);
edge = (1:ne)';
cellSide = [j;l];
scale = 3*sqrt(V);
delta = (mesh.centre(cellSide,:)-mesh.P(mesh.T([idx;other]),:))./scale(cellSide);
delta(ne+1:end,:) = -delta(ne+1:end,:);
B = sparse(reshape(cellSide+(0:2)*nt,[],1),repmat(edge,6,1),delta(:),3*nt,ne);
qCell = sum(A.*U(id,:),2);
fixed = ((q(:,1)-qCell)./scale).*(mesh.centre-mesh.P(mesh.T(:,1),:));
C = sparse(cellSide,[edge;edge],[ones(ne,1);-ones(ne,1)],nt,ne);
free = true(nt,1);
free(accumarray(id,(1:nt)',[],@min)) = false;  % одно опорное значение на ячейку
rhs = V.*div(id)-sum(q,2);
C = C(free,:);
% В этой системе каждая исходная ячейка независима от остальных.
K = [B'*B C'; C sparse(nnz(free),nnz(free))];
sol = K\[-B'*fixed(:);rhs(free)];
q(idx) = q(idx)+sol(1:ne);
q(other) = -q(idx);
assert(max(abs(sum(q,2)-V.*div(id))) < 1e-9*max(abs(q(:)))+1e-18, ...
    'Потоки в тетраэдрах не сбалансированы.');
% U(x) = sum_i q_i (x-P_i)/(3V). В отличие от усреднения в узлах
% это сохраняет phi и непроницаемость стенок. Касательные скорости
% могут различаться по сторонам грани, подслой у стенки не разрешён.
mesh.flowCentre = zeros(nt,3);
for k=1:4
    mesh.flowCentre = mesh.flowCentre+q(:,k).*(mesh.centre-mesh.P(mesh.T(:,k),:));
end
mesh.flowCentre = mesh.flowCentre./(3*V);
mesh.slope = div(id)/3;
mesh.triFlow = q(:,1);
mesh.tetVolume = V;
end
