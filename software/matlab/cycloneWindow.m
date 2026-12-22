function fig = cycloneWindow(project)
p = Cyclone('defaults');
state = [];
sz = get(groot,'ScreenSize');
width = min(1280,max(900,sz(3)-80));
windowHeight = min(850,max(640,sz(4)-100));
fig = figure('Name','ЦН-15 · Воздушный тракт','NumberTitle','off','MenuBar','none', ...
    'ToolBar','none','Units','pixels', ...
    'Position',[max(15,(sz(3)-width)/2) max(40,(sz(4)-windowHeight)/2) width windowHeight]);
set(fig,'Color','w','DefaultUicontrolBackgroundColor','w', ...
    'DefaultUicontrolForegroundColor',[.10 .18 .27],'DefaultUicontrolFontSize',10, ...
    'DefaultAxesXColor',[.24 .33 .41],'DefaultAxesYColor',[.24 .33 .41], ...
    'DefaultAxesZColor',[.24 .33 .41],'DefaultAxesColor','w');
left = uipanel(fig,'BackgroundColor','w','Units','normalized','Position',[.012 .018 .282 .966],'Title','Новый расчёт','FontWeight','bold','ForegroundColor',[.10 .18 .27]);
group = uitabgroup(left,'Units','normalized','Position',[.025 .31 .95 .68]);
main = uitab(group,'BackgroundColor','w','Title','Основные');
extra = uitab(group,'BackgroundColor','w','Title','Геометрия');
physics = uitab(group,'BackgroundColor','w','Title','Расчёт');
filterTab = uitab(group,'BackgroundColor','w','Title','Фильтр');
catalog = filterList();
controls = struct();
field(main,1,'Dmm','Диаметр D, мм');
controls.Dmm.TooltipString = 'Изменение диаметра требует нового расчёта воздуха.';
field(main,2,'Q','Расход на входе, м³/мин');
choice(main,3,'bottomBC','Пылесброс',{'Открытый','В сборник'},{'open','closed'});
levels = meshLevels();
choice(main,4,'level','Сетка',cellstr(levels.label'),cellstr(levels.key'));
field(main,5,'endTime','Время расчёта, с');
note(main,'При открытом сбросе проверяйте расход у двигателя.');
field(extra,1,'seatMm','Посадка трубы, мм');
field(extra,2,'tubeWallMm','Стенка трубы*, мм');
field(extra,3,'motorMm','Вход вентилятора Ø*, мм');
field(extra,4,'filterFromMotorMm','Фильтр от выхода*, мм');
field(extra,5,'binDiameterMm','Сборник Ø*, мм');
field(extra,6,'binHeightMm','Высота сборника*, мм');
field(extra,7,'screenThicknessMm','Толщина экрана*, мм');
note(extra,'* Принятые размеры. Посадка трубы по чертежу ≈ 10 мм.');
field(physics,1,'rho','Плотность ρ, кг/м³');
field(physics,2,'mu','Вязкость μ, Па·с');
field(physics,3,'suctionPa','Разрежение, Па');
field(physics,4,'maxCo','Число Куранта, макс.');
controls.suctionPa.TooltipString = 'Относительно атмосферного давления';
label(filterTab,[.028 .90 .94 .064],'Модель фильтра');
filterChoice = uicontrol(filterTab,'Style','popupmenu','Units','normalized', ...
    'Position',[.028 .82 .94 .07],'String',cellstr([catalog.name;"Свой коэффициент"]), ...
    'Value',find(catalog.K==p.filterK,1),'Callback',@chooseFilter,'Tag','filterModel');
field(filterTab,4,'filterK','K = ξ/(2F²), м⁻⁴');
controls.filterK.Callback = @editFilterK;
field(filterTab,5,'filterThicknessMm','Толщина фильтра*, мм');
filterInfo = label(filterTab,[.028 .265 .94 .14],'');
filterInfo.Tag = 'filterInfo';
showFilterInfo();
uicontrol(filterTab,'Style','pushbutton','Units','normalized','Position',[.028 .43 .938 .077], ...
    'Tag','caseSelection','BackgroundColor',[.04 .32 .56],'ForegroundColor','w','FontWeight','bold', ...
    'String','Подбор по кейсу','Callback',@openSelection);
note(filterTab,'* Эквивалентная толщина. Для K приняты м⁻⁴ по формуле, в таблице указаны м⁻².');
btn(left,.21,'Подготовить расчёт',@prepareClicked);
btn(left,.12,'Запустить OpenFOAM',@runClicked);
btn(left,.03,'Открыть результаты',@openClicked);
right = uipanel(fig,'BackgroundColor','w','Units','normalized','Position',[.305 .018 .683 .966],'BorderType','none');
label(right,[.005 .945 .12 .045],'Источник');
source = uicontrol(right,'Style','popupmenu','Units','normalized','Position',[.13 .951 .86 .039], ...
    'String',{'Текущая конфигурация'},'Callback',@sourceChanged,'Tag','source');
paths = {};
refreshSources();
status = label(right,[.005 .898 .985 .04],'Расчёт не выполнен');
set(status,'FontWeight','bold','Tag','status','ForegroundColor',[.12 .25 .34]);
label(right,[.005 .848 .093 .04],'Срез');
plane = uicontrol(right,'Style','popupmenu','Units','normalized','Position',[.1 .855 .16 .04], ...
    'String',{'Y = const','X = const','Z = const'},'Callback',@axisChanged);
label(right,[.28 .846 .16 .044],'Позиция, мм');
posEdit = uicontrol(right,'Style','edit','String','0','Units','normalized','Position',[.44 .852 .14 .042], ...
    'Callback',@positionEdited);
slider = uicontrol(right,'Style','slider','Min',-1,'Max',1,'Value',0,'Units','normalized', ...
    'Position',[.60 .863 .39 .024],'Callback',@sliderChanged);
ax(1) = axes(right,'Units','normalized','Position',[.07 .427 .34 .355]);
ax(2) = axes(right,'Units','normalized','Position',[.57 .427 .34 .355]);
tabs = uitabgroup(right,'Units','normalized','Position',[.002 .002 .993 .345]);
t1 = uitab(tabs,'BackgroundColor','w','Title','Расходы и перепады');
t2 = uitab(tabs,'BackgroundColor','w','Title','Сечения');
t3 = uitab(tabs,'BackgroundColor','w','Title','Формулы кейса');
t4 = uitab(tabs,'BackgroundColor','w','Title','Частицы');
particleButton = coffeePanel(t4,@selectedAir);
tables(1) = makeTable(t1,{'Показатель','Значение','Ед.','Примечание'},{194 103 58 205});
tables(2) = makeTable(t2,{'Сечение','Среднее p стат., Па'},{224 205});
tables(3) = makeTable(t3,{'При Q = Qвх','Перепад, Па','Условие'},{245 121 190});
resetView();
folder = Cyclone('current',p);
if isempty(folder)
    i = find(endsWith(string(paths),[filesep 'D060_Q150_20261209_164930_coarse']),1);
    if ~isempty(i), source.Value=i; folder=paths{i}; end
end
if ~isempty(folder), loadField(folder); end

    function field(parent,i,key,titleText)
        y = .90-(i-1)*.094;
        label(parent,[.028 y .63 .067],titleText);
        controls.(key) = uicontrol(parent,'Style','edit','Units','normalized', ...
            'Position',[.66 y+.008 .31 .067],'String',num2str(p.(key),15), ...
            'HorizontalAlignment','left','Tag',key,'Callback',@edited);
    end
    function choice(parent,i,key,titleText,items,values)
        y = .90-(i-1)*.094;
        label(parent,[.028 y .42 .067],titleText);
        controls.(key) = uicontrol(parent,'Style','popupmenu','Units','normalized', ...
            'Position',[.45 y+.004 .52 .07],'String',items,'UserData',values, ...
            'Tag',key,'Callback',@edited);
    end
    function note(parent,s)
        h = label(parent,[.028 .025 .94 .205],s);
        h.ForegroundColor = [.24 .27 .30];
    end
    function h = label(parent,position,s)
        h = uicontrol(parent,'Style','text','String',s,'HorizontalAlignment','left', ...
            'Units','normalized','Position',position,'FontSize',9);
    end
    function btn(parent,y,s,fn)
        uicontrol(parent,'Style','pushbutton','String',s,'Units','normalized', ...
            'Position',[.04 y .92 .074],'BackgroundColor',[.92 .95 .98],'FontSize',10,'Callback',fn);
    end
    function h = makeTable(parent,names,widths)
        h = uitable(parent,'Units','normalized','Position',[0 0 1 1], ...
            'BackgroundColor',[1 1 1; .945 .965 .98],'ForegroundColor',[.10 .18 .27], ...
            'ColumnName',names,'ColumnWidth',widths,'RowName',{},'FontSize',9,'Data',{});
    end
    function params = paramsNow()
        params = p;
        for key=string(fieldnames(controls))'
            h = controls.(key);
            if strcmp(h.Style,'edit')
                params.(key) = str2double(strrep(h.String,',','.'));
            else
                params.(key) = h.UserData{h.Value};
            end
        end
    end
    function openSelection(~,~)
        try
            if isempty(state)
                cfg = Cyclone('config',paramsNow());
            else
                cfg = state.cfg;
            end
            filterWindow(cfg);
        catch err
            errordlg(err.message,'Подбор по кейсу','modal');
        end
    end
    function chooseFilter(~,~)
        i = filterChoice.Value;
        if i<=height(catalog)
            controls.filterK.String = num2str(catalog.K(i),15);
        end
        showFilterInfo();
        edited([],[]);
    end
    function editFilterK(~,~)
        value = str2double(strrep(controls.filterK.String,',','.'));
        i = find(catalog.K==value,1);
        if isempty(i), i = height(catalog)+1; end
        filterChoice.Value = i;
        showFilterInfo();
        edited([],[]);
    end
    function showFilterInfo()
        i = filterChoice.Value;
        if i>height(catalog)
            filterInfo.String = 'Свой коэффициент K';
        elseif catalog.K(i)==0
            filterInfo.String = 'Без второй ступени';
        else
            filterInfo.String = sprintf('Частицы %g–%g мкм  ·  Ресурс ≈ %g ч', ...
                catalog.dMin(i),catalog.dMax(i),catalog.hours(i));
        end
    end
    function refreshSources()
        labels = {'Текущая конфигурация'};
        paths = {''};
        roots = {fullfile(project,'runs'),fullfile(fileparts(project),'CN15_Stage2','cases')};
        prefix = {'Расчёт','Архив Stage2'};
        for j=1:2
            ds = dir(roots{j});
            for i=find([ds.isdir])
                path = fullfile(roots{j},ds(i).name);
                conf = fullfile(path,'caseConfig.json');
                if ~isfile(conf) || (j==1 && ~isfile(fullfile(path,'completed.txt'))), continue; end
                c = jsondecode(fileread(conf));
                if ~available(path,c), continue; end
                labels{end+1} = sprintf('%s · D %g мм · Q %g м³/мин · %s',prefix{j},c.Dmm,c.Q,ds(i).name); %#ok<AGROW>
                if isfield(c,'filterK')
                    row = find(catalog.K==c.filterK,1);
                    if isempty(row)
                        labels{end} = sprintf('%s · K %g',labels{end},c.filterK);
                    else
                        labels{end} = sprintf('%s · %s',labels{end},catalog.name(row));
                    end
                end
                paths{end+1} = path; %#ok<AGROW>
            end
        end
        source.String = [labels {'Выбрать папку расчёта…'}];
        source.Value = 1;
    end
    function air = selectedAir()
        air = state;
    end
    function ok = available(folder,c)
        if isfield(c,'caseKey')
            ok = isfile(fullfile(folder,'completed.txt')) && ...
                isfile(airFieldFile(folder,c.endTime,'U')) && isfile(airFieldFile(folder,c.endTime,'p'));
        else
            ok = isfile(airFieldFile(folder,c.endTime,'U')) || isfile(airFieldFile(folder,c.endTime,'p')) || ...
                isfile(fullfile(folder,'air_balance.csv'));
        end
    end
    function resetView()
        particleButton.Enable = 'off';
        state = [];
        status.String = 'Расчёт не выполнен';
        for a=ax, cla(a,'reset'); axis(a,'off'); colorbar(a,'off'); end
        for t=tables, t.Data = {}; end
        set([posEdit plane slider],'Enable','off');
    end
    function edited(~,~)
        source.Value = 1;
        resetView();
        try
            folder = Cyclone('current',paramsNow());
            if ~isempty(folder), loadField(folder); end
        catch err
            status.String = ['Расчёт не выполнен · ' err.message];
        end
    end
    function prepareClicked(~,~)
        source.Value=1; resetView();
        try
            params = paramsNow();
            status.String='Подготовка сетки и словарей…'; drawnow;
            Cyclone('prepare',params);
            folder = Cyclone('current',params);
            if isempty(folder)
                status.String='Сетка и словари готовы к расчёту';
            else
                loadField(folder);
            end
        catch err
            showError(err);
        end
    end
    function runClicked(~,~)
        source.Value=1; resetView();
        try
            params = paramsNow();
            status.String='OpenFOAM рассчитывает поле…'; drawnow;
            folder = Cyclone('run',params);
            refreshSources();
            loadField(folder);
        catch err
            showError(err);
        end
    end
    function sourceChanged(~,~)
        openClicked();
    end
    function openClicked(varargin)
        resetView();
        try
            i = source.Value;
            if i==1
                folder = Cyclone('current',paramsNow());
            elseif i>numel(paths)
                folder = uigetdir(fileparts(project),'Папка с caseConfig.json');
                if isequal(folder,0), source.Value=1; return; end
            else
                folder = paths{i};
            end
            if ~isempty(folder), loadField(folder); end
        catch err
            showError(err);
        end
    end
    function loadField(folder)
        c = jsondecode(fileread(fullfile(folder,'caseConfig.json')));
        if ~available(folder,c)
            resetView(); return
        end
        state = cycloneResult(folder);
        if ~isempty(state.U), particleButton.Enable = 'on'; end
        [a,b,f] = resultTable(state);
        tables(1).Data=a; tables(2).Data=b; tables(3).Data=f;
        if isfield(c,'caseKey'), origin='Расчёт'; else, origin='Архив'; end
        if ~isfield(c,'modelVersion') || c.modelVersion<2, origin='Архив · сетка v1'; end
        status.String = sprintf('D %g мм · Qвх %g м³/мин · t %g с · %s',c.Dmm,c.Q,state.time,origin);
        status.TooltipString = folder;
        if ~isempty(state.U) || ~isempty(state.p)
            set([posEdit plane slider],'Enable','on');
            axisChanged();
        end
    end
    function showError(err)
        resetView();
        status.String=['Расчёт не выполнен · ' err.message];
        errordlg(err.message,'ЦН-15','modal');
    end
    function normal = selectedAxis()
        names='YXZ';
        normal=names(plane.Value);
    end
    function axisChanged(varargin)
        if isempty(state), return; end
        dim = selectedAxis()-'X'+1;
        coordinate = 1000*state.mesh.v(:,dim);
        lo=min(coordinate); hi=max(coordinate);
        if lo<0 && hi>0, at=0; else, at=(lo+hi)/2; end
        set(slider,'Min',lo,'Max',hi,'Value',at,'SliderStep',[.01 .1]);
        sliderChanged();
    end
    function positionEdited(~,~)
        v = str2double(strrep(posEdit.String,',','.'));
        if isfinite(v), slider.Value=min(max(v,slider.Min),slider.Max); end
        sliderChanged();
    end
    function sliderChanged(varargin)
        posEdit.String = sprintf('%.6g',slider.Value);
        if isempty(state), return; end
        cut = cycloneSlice(state,selectedAxis(),slider.Value);
        vals = {state.p,vecnorm(state.U,2,2)};
        names = {'Статическое давление, Па','Скорость, м/с'};
        dimNames = 'XYZ';
        for j=1:2
            a=ax(j); cla(a); colorbar(a,'off'); axis(a,'on');
            if isempty(vals{j})
                axis(a,'off'); title(a,'Поле отсутствует в архиве'); continue
            end
            if ~isempty(cut.faces)
                patch(a,'Faces',cut.faces,'Vertices',cut.vertices,'FaceVertexCData',vals{j}(cut.cells), ...
                    'FaceColor','flat','EdgeColor','none');
            end
            axis(a,'equal'); view(a,2); box(a,'on'); clim(a,'auto');
            dims = 1000*state.mesh.v(:,cut.axes);
            xlim(a,[min(dims(:,1)) max(dims(:,1))]); ylim(a,[min(dims(:,2)) max(dims(:,2))]);
            title(a,names{j},'FontSize',10);
            xlabel(a,[dimNames(cut.axes(1)) ', мм']); ylabel(a,[dimNames(cut.axes(2)) ', мм']);
            colorbar(a); colormap(a,parula(128));
        end
    end
end
