function cycloneMesh(caseDir,config)
% Гексаэдры между соседними сечениями циклона. Все длины в метрах.
lip = 4.56-1.74;
floorZ = 4.56-config.seatMm/config.Dmm;
boxZ = floorZ+[0 .25 .3125 .9375 1 1.25];
z = [0 .22 2 lip 3.475 4.135 4.26 4.56 boxZ];
if strcmp(config.bottomBC,'closed')
    z(end+1) = -config.binHeightMm/config.Dmm;
end
z = sort(uniquetol(z,1e-12,'DataScale',1));
for near = lip+[-.1 .1]
    if near>0 && near<4.26 && min(abs(z-near))>.035
        z = sort([z near]);
    end
end
profiles = meshLevels();
profile = profiles(profiles.key==string(config.level),:);
levels = [];
for i = 1:numel(z)-1
    step = profile.dz;
    if z(i+1)<=.221 || (z(i)>=lip-.101 && z(i+1)<=lip+.101)
        step = .48*step;
    elseif z(i+1)<=2 || (z(i)>=3.475 && z(i+1)<=4.135)
        step = .75*step;
    end
    n = max(1,ceil((z(i+1)-z(i))/step-1e-10));
    layer = linspace(z(i),z(i+1),n+1);
    levels = [levels layer(1:end-1)]; %#ok<AGROW>
end
levels(end+1) = z(end);
layers = cell(numel(levels)-1,1);
for i=1:numel(layers)
    mid = mean(levels(i:i+1));
    low = section(levels(i),mid,lip,profile,config);
    high = section(levels(i+1),mid,lip,profile,config);
    layers{i} = [low high];
end
hex = vertcat(layers{:});
xyz = reshape(hex,[],3);
[V,~,ids] = unique(round(xyz,12),'rows');
H = reshape(ids,size(hex,1),8);
% porousBafflePressure (uniformJump) усредняет phi_i/A_i по числу граней.
% Выравниваем A_i на перегородке, сохраняя границы короба и горловину.
% Плавно перераспределяем узлы от задней кромки последнего экрана.
edge = .625-2.8-(3+config.screenThicknessMm)/(2*config.Dmm);
plane = -config.filterOffset;
onFilter = abs(V(:,1)-plane)<1e-10;
strip = V(:,1)<edge-1e-10 & V(:,1)>=plane-1e-10;
blend = min(1,(edge-V(strip,1))/(edge-plane));
for dim = 2:3
    axisNodes = unique(V(onFilter,dim));
    uniform = linspace(axisNodes(1),axisNodes(end),numel(axisNodes))';
    [found,loc] = ismember(V(strip,dim),axisNodes);
    assert(all(found),'Несогласованные узлы перед фильтром.');
    V(strip,dim) = V(strip,dim)+blend.*(uniform(loc)-V(strip,dim));
end
% Порядок вершин каждой грани задаёт внешнюю нормаль.
side = [4 3 2 1;5 6 7 8;1 2 6 5;2 3 7 6;3 4 8 7;4 1 5 8];
F = reshape(permute(reshape(H(:,side'),size(H,1),4,6),[1 3 2]),[],4);
owner = repmat((1:size(H,1))',6,1);
[~,~,group] = unique(sort(F,2),'rows');
first = accumarray(group,(1:numel(group))',[],@min);
last = accumarray(group,(1:numel(group))',[],@max);
assert(all(accumarray(group,1)<=2),'Грань принадлежит более чем двум ячейкам.');
inner = first~=last;
i = first(inner);
j = last(inner);
flip = owner(i)>owner(j);
tmp = i(flip);
i(flip) = j(flip);
j(flip) = tmp;
[~,order] = sortrows([owner(i) owner(j)]);
i = i(order);
j = j(order);
nei = owner(j);
outer = first(~inner);
faces = F(outer,:);
x = reshape(V(faces,1),size(faces));
height = reshape(V(faces,3),size(faces));
tag = 4*ones(size(outer));
tag(all(abs(x-.6)<1e-10,2) & all(height<=4.135+1e-10,2)) = 1;
datum = min(V(:,3));
tag(all(abs(height-datum)<1e-10,2)) = 3;
xEnd = -3.125;
y = reshape(V(faces,2),size(faces));
motorRadius = config.motorMm/(2*config.Dmm);
r = hypot(y,height-floorZ-.625);
atEnd = all(abs(x-xEnd)<1e-10,2);
tag(atEnd & all(r<=motorRadius+1e-9,2)) = 2;
% Сохраняем пары совпадающих граней в одинаковом порядке.
% На первой стороне нормаль направлена к двигателю (-x).
coords = reshape(V(F(i,:),1),[],4);
elev = reshape(V(F(i,:),3),[],4);
split = all(abs(coords+config.filterOffset)<1e-10,2) & all(elev>=floorZ-1e-10,2);
front = i(split);
back = j(split);
frontX = mean(reshape(V(H(owner(front),:),1),[],8),2);
swap = frontX < -config.filterOffset;
[front(swap),back(swap)] = deal(back(swap),front(swap));
F(back,:) = F(front,[1 4 3 2]);
outer = [outer;front;back];
tag = [tag;5*ones(size(front));6*ones(size(back))];
i = i(~split);
nei = nei(~split);
assert(~isempty(front) && any(tag==1) && any(tag==2),'Пустое контрольное сечение.');
[tag,order] = sort(tag);
idx = [i;outer(order)];
F = F(idx,:);
owner = owner(idx);
V = V*config.D;
ff = F(numel(nei)+find(tag==5),:);
areas = vecnorm(cross(V(ff(:,3),:)-V(ff(:,1),:),V(ff(:,4),:)-V(ff(:,2),:),2),2,2)/2;
target = prod(config.boxRatio(2:3))*config.D^2/numel(areas);
assert(all(abs(areas-target)<1e-9*target),'Площади граней фильтра должны быть одинаковыми.');
poly = fullfile(caseDir,'constant','polyMesh');
mkdir(poly);
writeList(poly,'points','vectorField',V,'(%.15g %.15g %.15g)\n');
writeList(poly,'faces','faceList',F-1,'4(%d %d %d %d)\n');
writeList(poly,'owner','labelList',owner-1,'%d\n');
writeList(poly,'neighbour','labelList',nei-1,'%d\n');
names = ["inlet","outlet","dustOutlet","walls","filterFront","filterBack"];
types = ["patch","patch","patch","wall","cyclic","cyclic"];
if isfield(config,'bottomBC') && strcmp(config.bottomBC,'closed')
    types(3) = "wall";
end
fid = fopen(fullfile(poly,'boundary'),'w');
guard = onCleanup(@() fclose(fid));
header(fid,'polyBoundaryMesh','boundary');
fprintf(fid,'%d\n(\n',numel(names));
offset = numel(nei);
for k=1:numel(names)
    n = sum(tag==k);
    fprintf(fid,'%s\n{\n type %s;\n nFaces %d;\n startFace %d;\n',names(k),types(k),n,offset);
    if k>=5
        fprintf(fid,' neighbourPatch %s;\n transform noOrdering;\n',names(11-k));
    end
    fprintf(fid,'}\n');
    offset = offset+n;
end
fprintf(fid,')\n');
clear guard
gd = fullfile(caseDir,'geometry');
mkdir(gd);
fid = fopen(fullfile(gd,'air.obj'),'w');
guard = onCleanup(@() fclose(fid));
fprintf(fid,'v %.15g %.15g %.15g\n',V');
for k=1:4
    q = F(numel(nei)+find(tag==k),:);
    fprintf(fid,'g %s\n',names(k));
    fprintf(fid,'f %d %d %d\n',[q(:,[1 2 3]);q(:,[1 3 4])]');
end
clear guard
% Внутренние грани на торце трубы. owner в нижнем слое, нормаль +z.
zPipe = 4.56*config.D;
inside = F(1:numel(nei),:);
atMouth = all(abs(reshape(V(inside,3),[],4)-zPipe)<1e-10,2);
radius = reshape(hypot(V(inside,1),V(inside,2)),[],4);
ids = find(atMouth & all(radius<=.295*config.D+1e-10,2));
faces = F(ids,:);
area = vecnorm(cross(V(faces(:,3),:)-V(faces(:,1),:), ...
    V(faces(:,4),:)-V(faces(:,2),:),2),2,2)/2;
zCenter = mean(reshape(V(H,3),[],8),2);
low = owner(ids);
high = nei(ids);
w = (zCenter(high)-zPipe)./(zCenter(high)-zCenter(low));
assert(~isempty(ids) && all(w>0 & w<1),'Сечение трубы не связано с коробом.');
writetable(table(ids,low,high,w,area),fullfile(gd,'pipeFaces.csv'));
g.boxFloor_m = floorZ*config.D;
g.boxRatio = config.boxRatio;
g.filterX_m = -config.filterOffset*config.D;
g.outletX_m = xEnd*config.D;
g.boxWidth_m = config.boxRatio(2)*config.D;
g.boxHeight_m = config.boxRatio(3)*config.D;
g.filterArea_m2 = g.boxWidth_m*g.boxHeight_m;
g.motorDiameter_m = config.motorMm/1000;
g.seat_m = config.seatMm/1000;
g.binBottom_m = datum*config.D;
g.D_m = config.D;
g.d_m = .59*config.D;
g.d1_m = .4*config.D;
g.Hk_m = 2*config.D;
g.a_m = .66*config.D;
g.b_m = .26*config.D;
g.l_m = .6*config.D;
g.Hc_m = 2.26*config.D;
g.H_m = 4.56*config.D;
g.hin_m = config.hin;
g.z_lid_m = 4.26*config.D;
g.z_inlet_top_m = 4.135*config.D;
g.z_inlet_floor_m = 3.475*config.D;
g.tube_wall_m = config.tubeWallMm/1000;
g.z_pipe_lip_m = lip*config.D;
writelines(jsonencode(g),fullfile(gd,'geometry.json'));
end

function Q = section(z,mid,lip,profile,config)
n = profile.side;
nr = profile.innerBands;
no = profile.outerBands;
ns = 4*n;
theta = -pi/4+(0:ns-1)'*2*pi/ns;
[~,a] = min(abs(theta-asin(.48)));
[~,b] = min(abs(theta-pi/2));
theta(a) = asin(.48);
if n==8
    theta(a:b-1) = linspace(theta(a),deg2rad(70),b-a);
end
circle = [cos(theta) sin(theta)];
corners = .125*[1 -1;1 1;-1 1;-1 -1;1 -1];
square = zeros(ns,2);
for i=1:4
    rows = (i-1)*n+(1:n);
    square(rows,:) = corners(i,:)+(0:n-1)'/n.*diff(corners(i:i+1,:));
end
[x,y] = ndgrid(linspace(-.125,.125,n+1));
pts = [x(:) y(:)];
idx = reshape(1:numel(x),size(x));
a0 = idx(1:end-1,1:end-1);
base = a0(:)+[0 1 n+2 n+1];
Q = reshape(pts(base,:),[],4,2);
bore = .295*circle;
Q = [Q;bands(square,bore,nr,true)];
if mid<=4.26
    pipe = (.295+min(.05,config.tubeWallMm/config.Dmm+.25*max(0,lip-z)))*circle;
    if mid<lip
        Q = [Q;bands(bore,pipe,1,true)];
    end
    Q = [Q;bands(pipe,.5*circle,no,true)];
    if mid>3.475 && mid<4.135
        mouth = [.6*ones(b-a+1,1) linspace(.24,.50,b-a+1)'];
        Q = [Q;bands(.5*circle(a:b,:),mouth,no,false)];
    end
end
scale = .4+.6*min(max(z,0)/2,1);
Q = Q*scale;
if mid<0
    binRadius = config.binDiameterMm/(2*config.Dmm);
    Q = [Q;bands(.2*circle,binRadius*circle,no,true)];
end
floorZ = 4.56-config.seatMm/config.Dmm;
if mid>floorZ
    wall = (.295+config.tubeWallMm/config.Dmm)*circle;
    if mid>4.56
        Q = [Q;bands(bore,wall,1,true)];
    end
    rim = square*5;
    rim(:,1) = max(rim(:,1),0)+min(rim(:,1),0)*(.34/.625);
    % На боковых рёбрах задаём края экранов и контур круглого выпуска.
    t = linspace(-.625,.625,n+1);
    yMarks = [-.625 -.55 -.3125 0 .3125 .55 .625];
    if n==8
        yMarks = [-.625 -.55 -.3125 -.15 0 .15 .3125 .55 .625];
    end
    rim(:,2) = interp1(t,yMarks,rim(:,2),'linear','extrap');
    Q = [Q;bands(wall,rim,no,true)];
    left = rim(2*n+(1:n+1),:);
    slot = 3/config.Dmm;  % ширина прорези по развёртке, стр. 35
    % Два нижних и один верхний экран. Ширина 1.1D и высота D.
    xScreen = .625-[1 1.9 2.8]-slot/2;
    halfThickness = config.screenThicknessMm/(2*config.Dmm);
    stops = sort([-.34 xScreen-halfThickness xScreen+halfThickness -config.filterOffset -3.125],'descend');
    for k=1:numel(stops)-1
        nStrip = max(1,ceil((stops(k)-stops(k+1))/(1.25/n)-1e-9));
        from = [stops(k)*ones(n+1,1) left(:,2)];
        to = [stops(k+1)*ones(n+1,1) left(:,2)];
        strip = bands(from,to,nStrip,false);
        stripX = (stops(k)+stops(k+1))/2;
        screen = find(abs(xScreen-stripX)<halfThickness-1e-10,1);
        if ~isempty(screen)
            bottomScreen = screen~=2;
            if (bottomScreen && mid<floorZ+1) || (~bottomScreen && mid>floorZ+.25)
                strip = strip(abs(mean(strip(:,:,2),2))>.55-1e-10,:,:);
            end
        end
        Q = [Q;strip]; %#ok<AGROW>
    end
end
Q(:,:,3) = z;
if mid>floorZ
    % Круглая горловина по центру торца. Стенки короба остаются плоскими.
    alpha = min(1,max(0,(-Q(:,:,1)-config.filterOffset)/(3.125-config.filterOffset)));
    y = Q(:,:,2);
    h = z-floorZ-.625;
    rs = max(abs(y),abs(h));
    rc = hypot(y,h);
    motorR = config.motorMm/(2*config.Dmm);
    shift = (motorR*rs./max(rc,eps)-.3125).*min(rs/.3125,(.625-rs)/.3125);
    factor = 1+alpha.*shift./max(rs,eps);
    Q(:,:,2) = y.*factor;
    Q(:,:,3) = floorZ+.625+h.*factor;
end
end

function Q = bands(start,finish,n,wrap)
j = 1:size(start,1)-~wrap;
k = mod(j,size(start,1))+1;
Q = zeros(numel(j)*n,4,2);
for i=1:n
    low = start+(finish-start)*(i-1)/n;
    high = start+(finish-start)*i/n;
    rows = (i-1)*numel(j)+(1:numel(j));
    Q(rows,:,:) = permute(cat(3,low(j,:),high(j,:),high(k,:),low(k,:)),[1 3 2]);
end
end

function writeList(folder,name,cls,A,fmt)
fid = fopen(fullfile(folder,name),'w');
guard = onCleanup(@() fclose(fid));
header(fid,cls,name);
fprintf(fid,'%d\n(\n',size(A,1));
fprintf(fid,fmt,A');
fprintf(fid,')\n');
end

function header(fid,cls,name)
fprintf(fid,'FoamFile\n{\nversion 2.0;\nformat ascii;\nclass %s;\nobject %s;\n}\n',cls,name);
end
