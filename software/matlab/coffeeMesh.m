function mesh = coffeeMesh(r,dispersion)
% Тетраэдры, градиенты барицентрических координат и интерполяция U из Stage2.
if nargin<2, dispersion=false; end
v = r.mesh.v;
f = r.mesh.f;
owner = r.mesh.owner;
nei = r.mesh.nei;
n = r.mesh.n;
patch = zeros(size(owner));
names = {'inlet','outlet','dustOutlet','walls','filterFront','filterBack'};
for j=1:numel(names)
    if isfield(r.mesh.patch,names{j})
        patch(r.mesh.patch.(names{j})) = j;
    end
end
face = [f;f(1:numel(nei),:)];
cellId = [owner;nei];
inc = sparse(repmat(cellId,4,1),face(:),1,n,size(v,1))>0;
center = (inc*v)./sum(inc,2);
tri = [face(:,[1 2 3]);face(:,[1 3 4])];
cellId = repmat(cellId,2,1);
% Центр объёма усечённой ячейки конуса отличается от среднего по вершинам.
base = center(cellId,:);
a = v(tri(:,1),:)-base;
b = v(tri(:,2),:)-base;
c3 = v(tri(:,3),:)-base;
volume = abs(sum(a.*cross(b,c3,2),2));
sumVolume = accumarray(cellId,volume);
for axis=1:3
    moment = volume.*(a(:,axis)+b(:,axis)+c3(:,axis))/4;
    center(:,axis) = center(:,axis)+accumarray(cellId,moment)./sumVolume;
end
T = [size(v,1)+cellId tri];
mesh.P = [v;center];
mesh.tr = triangulation(T,mesh.P);
mesh.adj = neighbors(mesh.tr);
mesh.T = T;
tag = [patch;zeros(size(nei))];
% На трёх экранах скотч обращён к набегающему потоку (стр. 37).
% Ищем передние плоскости внутри короба по его сохранённой сетке.
if isfield(r.mesh.patch,'filterFront')
    filterNodes = unique(f(r.mesh.patch.filterFront,:));
    floorZ = min(v(filterNodes,3));
    walls = r.mesh.patch.walls;
    faces = f(walls,:);
    x = reshape(v(faces,1),size(faces));
    z = reshape(v(faces,3),size(faces));
    normal = cross(v(faces(:,3),:)-v(faces(:,1),:),v(faces(:,4),:)-v(faces(:,2),:),2);
    tol = 1e-8*r.cfg.D;
    sticky = max(x,[],2)-min(x,[],2)<tol & normal(:,1)<0 & ...
        x(:,1)<-.34*r.cfg.D & x(:,1)>min(v(:,1))+tol & min(z,[],2)>=floorZ-tol;
    tag(walls(sticky)) = 7;
end
mesh.tag = [tag;tag];
a = mesh.P(T(:,1),:);
x = mesh.P(T(:,2),:)-a;
y = mesh.P(T(:,3),:)-a;
z = mesh.P(T(:,4),:)-a;
det = sum(x.*cross(y,z,2),2);
assert(all(abs(det)>eps*r.cfg.D^3),'Вырожденная ячейка.');
mesh.g1 = cross(y,z,2)./det;
mesh.g2 = cross(z,x,2)./det;
mesh.g3 = cross(x,y,2)./det;
mesh.g0 = -mesh.g1-mesh.g2-mesh.g3;
mesh.h = 1./max([vecnorm(mesh.g0,2,2) vecnorm(mesh.g1,2,2) ...
    vecnorm(mesh.g2,2,2) vecnorm(mesh.g3,2,2)],[],2);
% Скорости в узлах из примыкающих ячеек. На стенках U=0.
vertexCount = full(sum(inc,1))';
wallFaces = patch==4;
if isfield(r.cfg,'bottomBC') && strcmp(r.cfg.bottomBC,'closed')
    wallFaces = wallFaces | patch==3;
end
wall = unique(f(wallFaces,:));
inlet = unique(f(patch==1,:));
speed = r.cfg.Q_SI/(.26*.66*r.cfg.D^2);
node = (inc'*r.U)./vertexCount;
node(wall,:) = 0;
node(inlet,:) = repmat([-speed 0 0],numel(inlet),1);
mesh.U = [node;r.U];
if dispersion
    fk = airFieldFile(r.folder,r.time,'k');
    fw = airFieldFile(r.folder,r.time,'omega');
    assert(isfile(fk) && isfile(fw),'Для расчёта пульсаций нужны k и omega того же момента времени.');
    k = foamScalar(fileread(fk),'internalField');
    omega = foamScalar(fileread(fw),'internalField');
    if isscalar(k), k=repmat(k,n,1); end
    if isscalar(omega), omega=repmat(omega,n,1); end
    assert(numel(k)==n && numel(omega)==n && all(k>=0 & omega>0),'Проверьте поля k и omega.');
    mesh.k = k;
    mesh.eddyTime = 1./(.09*omega);  % k/epsilon в k-omega SST
    sigma = sqrt((2/3)*k);
    mesh.sigma = [(inc'*sigma)./vertexCount;sigma];
    mesh.sigma(wall) = 0;
end
mesh.cellId = cellId;
mesh.centre = a+(x+y+z)/4;
mesh.section = zeros(size(cellId));
% Отмечаем именно отверстия трубы. Центральная струя входит снизу.
if isfield(r.mesh.patch,'filterFront')
    geom = fullfile(r.folder,'geometry','geometry.json');
    if isfile(geom)
        g = jsondecode(fileread(geom));
    else
        g = struct();
    end
    % Для старых полей ЦН-15 без метаданных проверяем сечения по самой сетке.
    if ~isfield(g,'d_m'), g.d_m=.59*r.cfg.D; end
    if ~isfield(g,'H_m'), g.H_m=4.56*r.cfg.D; end
    if ~isfield(g,'z_pipe_lip_m'), g.z_pipe_lip_m=g.H_m-1.74*r.cfg.D; end
    zFace = reshape(v(face,3),size(face));
    radial = reshape(hypot(v(face,1),v(face,2)),size(face));
    inPipe = all(radial<=g.d_m/2+tol,2);
    lip = inPipe & all(abs(zFace-g.z_pipe_lip_m)<tol,2);
    mouth = inPipe & all(abs(zFace-g.H_m)<tol,2);
    assert(any(lip) && any(mouth),'Не найдены сечения выхлопной трубы.');
    section = lip+2*mouth;
    mesh.section = [section;section];
end
mesh.fluxMode = isfield(r,'phi') && ~isempty(r.phi);
if mesh.fluxMode
    flow = [r.phi;-r.phi(1:numel(nei))];
    mesh = coffeeFlux(mesh,flow,r.U,abs(det)/6);
end
end
