function mesh = readPolyMesh(folder)
% Чтение ASCII polyMesh из Stage2. Индексы после чтения начинаются с 1.
poly = fullfile(folder,'constant','polyMesh');
v = list('points',3);
f = list('faces',5);
assert(all(f(:,1)==4),'Ожидались четырёхугольные грани.');
mesh.v = v;
f = f(:,2:end)+1;
mesh.f = f;
mesh.owner = list('owner',1)+1;
mesh.nei = list('neighbour',1)+1;
mesh.n = max(mesh.owner);
body = fileread(fullfile(poly,'boundary'));
entries = regexp(body,'(\w+)\s*\{([^{}]*(?<!\w)nFaces\s+\d+[^{}]*)\}','tokens');
for k=1:numel(entries)
    pair = entries{k};
    n = sscanf(regexp(pair{2},'(?<=nFaces)\s+\d+','match','once'),'%d');
    first = sscanf(regexp(pair{2},'(?<=startFace)\s+\d+','match','once'),'%d');
    mesh.patch.(pair{1}) = first+(1:n)';
end
mesh.area = vecnorm(cross(v(f(:,3),:)-v(f(:,1),:),v(f(:,4),:)-v(f(:,2),:),2),2,2)/2;
    function A = list(name,cols)
        raw = fileread(fullfile(poly,name));
        raw = regexprep(raw,'(?s)/\*.*?\*/|//[^\n]*',' ');
        raw = regexprep(raw,'(?s)^.*?FoamFile\s*\{[^}]*\}','');
        start = find(raw=='(',1);
        count = sscanf(raw(1:start-1),'%d',1);
        A = reshape(sscanf(regexprep(raw(start:end),'[()]',' '),'%f'),cols,[])';
        assert(size(A,1)==count,'Неполный список %s.',name);
    end
end
