function cut = cycloneSlice(r,normal,positionMm)
% Пересечение исходных ячеек плоскостью. Цвет задаёт значение в ячейке.
mesh = r.mesh;
v = mesh.v*1000;
axisID = find('XYZ'==upper(char(normal)),1);
assert(~isempty(axisID),'Неверная ось среза.');
axes2 = setdiff(1:3,axisID,'stable');
coord = v(:,axisID);
limits = [min(coord) max(coord)];
pos = min(max(positionMm,limits(1)),limits(2));
% Если плоскость совпадает с гранью, берём ячейки с одной стороны.
epsCut = max(diff(limits),1)*1e-10;
if any(abs(coord-pos)<epsCut)
    if pos>=limits(2)-epsCut, pos = pos-epsCut; else, pos = pos+epsCut; end
end
f = mesh.f;
fCoord = reshape(coord(f),size(f));
faceIDs = find(min(fCoord,[],2)<pos & max(fCoord,[],2)>pos);
crossed = f(faceIDs,:);
first = crossed;
last = crossed(:,[2 3 4 1]);
ha = coord(first); hb = coord(last);
hit = (ha<pos & hb>pos) | (hb<pos & ha>pos);
faceIDs = repmat(faceIDs,4,1);
faceIDs = faceIDs(hit(:));
a = first(hit); b = last(hit);
% Нумерация единственного узла среза на ребре общая для обеих ячеек.
[edges,~,ids] = unique(sort([a b],2),'rows');
a = edges(:,1); b = edges(:,2);
t = (pos-coord(a))./(coord(b)-coord(a));
points = v(a,axes2)+t.*(v(b,axes2)-v(a,axes2));
internal = faceIDs<=numel(mesh.nei);
pairs = unique([mesh.owner(faceIDs) ids;mesh.nei(faceIDs(internal)) ids(internal)],'rows');
cut.vertices = points;
cut.axes = axes2;
cut.faces = zeros(0,3); cut.cells = zeros(0,1);
if isempty(pairs), return; end
[cells,~,group] = unique(pairs(:,1));
count = accumarray(group,1);
id = pairs(:,2);
centres = [accumarray(group,points(id,1))./count accumarray(group,points(id,2))./count];
offset = points(id,:)-centres(group,:);
[~,order] = sortrows([group atan2(offset(:,2),offset(:,1))]);
within = (1:numel(id))'-repelem(cumsum(count)-count,count);
faces = nan(numel(cells),max(count));
faces(sub2ind(size(faces),group(order),within)) = id(order);
keep = count>=3;
cut.faces = faces(keep,:);
cut.cells = cells(keep);
end
