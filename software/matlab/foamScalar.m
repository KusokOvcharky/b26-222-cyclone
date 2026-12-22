function values = foamScalar(body,key)
% Числовые скаляры ASCII из поля или из блока граничного условия.
data = regexp(body,['(?<!\w)' key '\s+(uniform|nonuniform)\s+([^;]+);'],'tokens','once');
assert(~isempty(data),'В поле OpenFOAM отсутствует %s.',key);
if strcmp(data{1},'uniform')
    values = str2double(strtrim(data{2}));
else
    list = regexp(data{2},'(\d+)\s*\(([^)]*)\)','tokens','once');
    assert(~isempty(list),'Не удалось прочитать список %s.',key);
    values = sscanf(list{2},'%f');
    assert(numel(values)==str2double(list{1}),'Неполное поле %s.',key);
end
assert(all(isfinite(values)),'Нечисловое значение в %s.',key);
end
