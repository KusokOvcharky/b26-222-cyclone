function foamSettings(caseDir,config)
% Подставляем параметры опыта в словари OpenFOAM.
a = .66*config.D;
b = .26*config.D;
u = config.Q_SI/(a*b);
dh = 2*a*b/(a+b);
v.k = 1.5*(.05*u)^2;
v.omega = sqrt(v.k)/(.09^.25*.07*dh);
v.flow = config.Q_SI;
v.inletX = -u;
v.pTop = -config.suctionPa/config.rho;
v.nu = config.mu/config.rho;
v.endTime = config.endTime;
v.interval = config.writeInterval;
v.dt = min(v.interval/30,.005*config.D/u);
v.maxCo = config.maxCo;
v.maxDt = v.interval/4;
src = fullfile(fileparts(mfilename('fullpath')),'template');
for group = ["0","constant","system"]
    folder = fullfile(caseDir,group);
    if ~isfolder(folder)
        mkdir(folder);
    end
    files = dir(fullfile(src,group,'*'));
    for f = files(~[files.isdir])'
        body = fileread(fullfile(f.folder,f.name));
        for key = string(fieldnames(v))'
            body = replace(body,"@"+key+"@",sprintf('%.15g',v.(key)));
        end
        if group=="0" && isfield(config,'bottomBC') && strcmp(config.bottomBC,'closed')
            % Закрытый пылесборник: для воздуха нижняя грань имеет условия стенки.
            wall = regexp(body,'walls\s*\{([^}]*)\}','tokens','once');
            assert(~isempty(wall),'В шаблоне %s отсутствует условие для стенок.',f.name);
            body = regexprep(body,'dustOutlet\s*\{[^}]*\}',"dustOutlet {"+wall{1}+"}");
        end
        if isfield(config,'withBox') && config.withBox
            if group=="0"
                entry = "type cyclic;";
                if strcmp(f.name,'p')
                    % cycloneMesh гарантирует равную площадь граней: mean(phi_i/A_i)=sum(phi_i)/A.
                    % Кинематический скачок равен -K*Qф*abs(Qф), K в м^-4, Qф в м³/с.
                    area = prod(config.boxRatio(2:3))*config.D^2;
                    lengthM = config.filterThicknessMm/1000;
                    inertial = 2*config.filterK*area^2/lengthM;
                    entry = sprintf(['type porousBafflePressure; patchType cyclic; D 0; I %.15g; ' ...
                        'length %.15g; uniformJump true; jump uniform 0; value uniform 0;'],inertial,lengthM);
                end
                extra = sprintf('filterFront { %s }\nfilterBack { %s }\n',entry,entry);
                body = regexprep(body,'}\s*$',char(string(extra)+"}"+newline));
            elseif strcmp(f.name,'controlDict')
                object = regexp(body,'q_outlet\s*\{[^}]+\}','match','once');
                extra = replace(object,"outlet","filterFront");
                body = regexprep(body,'}\s*$',char(string(extra)+newline+"}"+newline));
            end
        end
        fid = fopen(fullfile(folder,f.name),'w');
        guard = onCleanup(@() fclose(fid));
        fprintf(fid,'%s',body);
        clear guard
    end
end
end
