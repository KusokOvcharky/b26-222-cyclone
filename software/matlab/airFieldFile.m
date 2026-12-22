function path = airFieldFile(folder,t,name)
% В старых папках один момент может быть записан как 2, 2.0 или 2e+00.
path = fullfile(folder,sprintf('%.12g',t),name);
if isfile(path)
    return
end
dirs = dir(folder);
times = str2double({dirs.name});
match = find([dirs.isdir] & abs(times-t)<1e-8);
for k = match(:)'
    candidate = fullfile(folder,dirs(k).name,name);
    if isfile(candidate)
        path = candidate;
        return
    end
end
end
