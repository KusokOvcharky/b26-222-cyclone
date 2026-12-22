function f = filterWindow(cfg)
if nargin<1, cfg=Cyclone('config',struct('Q',.70)); end
f=figure('Name','ЦН-15 · Подбор фильтра','NumberTitle','off', ...
    'MenuBar','none','ToolBar','none','Tag','filterWindow','Units','pixels');
set(f,'Color','w','DefaultUicontrolBackgroundColor','w', ...
    'DefaultUicontrolForegroundColor',[.10 .18 .27],'DefaultUicontrolFontSize',10, ...
    'DefaultAxesXColor',[.24 .33 .41],'DefaultAxesYColor',[.24 .33 .41], ...
    'DefaultAxesZColor',[.24 .33 .41],'DefaultAxesColor','w');
sz=get(groot,'ScreenSize');
f.Position=[20 30 min(1120,max(780,sz(3)-70)) min(570,max(460,sz(4)-115))];
movegui(f,'center');
label(.02,.924,.20,'Схема');
branches=uicontrol(f,'Style','popupmenu','Units','normalized','Position',[.02 .857 .19 .068], ...
    'String',{'Один циклон','Два параллельно'},'Tag','branchNumber','Callback',@refresh);
diam=inputBox(.22,'D, мм',num2str(cfg.Dmm,15)); diam.Tag='selectionDmm';
q=inputBox(.37,'Q общий, м³/мин',num2str(cfg.Q,15)); q.Tag='selectionQ';
lo=inputBox(.54,'Унос от, мкм','1');
hi=inputBox(.69,'Унос до, мкм','5');
d=inputBox(.84,'Средний d, мкм','107');
summary=label(.02,.778,.965,'');
choice=label(.02,.712,.965,'');
choice.FontWeight='bold'; choice.ForegroundColor=[.04 .32 .56];
t=uitable(f,'Units','normalized','Position',[.02 .155 .96 .54],'RowName',{}, ...
    'BackgroundColor',[1 1 1; .945 .965 .98],'ForegroundColor',[.10 .18 .27], ...
    'ColumnWidth',{244 60 65 65 87 90 90 90 68 65}, ...
    'ColumnName',{'Фильтр','Часы','От, мкм','До, мкм','Δpц, Па','Δpф, Па','Σ, Па','Q макс.','Размер','Итог'});
label(.02,.077,.96,'Q ≥ 0,70 м³/мин  ·  Σ ≤ 530 Па  ·  Общий фильтр, без утечек и потерь в коллекторах.');
label(.02,.015,.96,'Унос 1–5 мкм при Qвх = 1,5 м³/мин принят для примера. Средний d = 107 мкм условный.');
refresh();
    function h=label(x,y,w,s)
        h=uicontrol(f,'Style','text','Units','normalized','Position',[x y w .061], ...
            'HorizontalAlignment','left','String',s,'FontSize',10);
    end
    function h=inputBox(x,s,v)
        label(x,.924,.15,s);
        h=uicontrol(f,'Style','edit','Units','normalized','Position',[x .862 .137 .064], ...
            'String',v,'Callback',@refresh);
    end
    function refresh(varargin)
        number=@(h)str2double(strrep(h.String,',','.'));
        try
            local=cfg;
            local.Dmm=number(diam);
            validateattributes(local.Dmm,{'numeric'},{'finite','positive','real','scalar'});
            local.D=local.Dmm/1000;
            [a,b]=filterSelection(branches.Value,number(q),[number(lo) number(hi)],number(d),local);
            summary.String=sprintf('На ветвь %.4g м³/мин     d₅₀ = %.3f мкм     η по (8) = %.3f %%     ρ кофе = 600 кг/м³', ...
                a.Qbranch_m3min(1),a.d50_um(1),a.eta8_pct(1));
            if isempty(b)
                choice.String='Нет подходящих фильтров';
            else
                choice.String=sprintf('%s  ·  Ресурс %g ч  ·  Суммарный перепад %.3f Па', ...
                    b.name,b.hours,b.total_Pa);
            end
            yn={'нет';'да'};
            t.Data=[cellstr(a.name) num2cell([a.hours a.dMin a.dMax round(a.cyclone_Pa,3) ...
                round(a.filter_Pa,4) round(a.total_Pa,3) round(a.Qmax_m3min,5)]) yn(1+a.covers) yn(1+a.pass)];
            f.UserData=a;
        catch err
            summary.String='Проверьте введённые параметры.';
            choice.String=err.message;
            t.Data={}; f.UserData=[];
        end
    end
end
