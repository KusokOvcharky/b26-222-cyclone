function fig = coffeeTable(b,viewer)
if nargin<2, viewer=[]; end
[P,e]=particleResults(b);
fig=figure('Name','ЦН-15 · Итог по частицам','NumberTitle','off', ...
    'MenuBar','none','ToolBar','none','Tag','coffeeTable','Units','pixels');
set(fig,'Color','w','DefaultUicontrolBackgroundColor','w', ...
    'DefaultUicontrolForegroundColor',[.10 .18 .27],'DefaultUicontrolFontSize',10, ...
    'DefaultAxesXColor',[.24 .33 .41],'DefaultAxesYColor',[.24 .33 .41], ...
    'DefaultAxesZColor',[.24 .33 .41],'DefaultAxesColor','w');
sz=get(groot,'ScreenSize');
fig.Position=[25 40 min(1240,max(780,sz(3)-70)) min(710,max(540,sz(4)-115))];
movegui(fig,'center');
head=label(.94,sprintf('D = %g мм     Qвх = %g м³/мин     %s, d = %g мкм     N = %d     t = %g с', ...
    b.airConfig.Dmm,b.airConfig.Q,b.grain.name,P.diameter_um(1),height(P),e.time_s));
head.FontWeight='bold'; head.FontSize=11;
label(.888,sprintf('d₅₀ = %.3f мкм     η по (8) = %.2f %%     По массе (10) = %.2f %%     Экраны = %.2f %%', ...
    e.d50_um,e.eta8_pct,e.eta10_pct,e.screen_pct));
name='Без второй ступени'; range='';
if e.hasFilter
    name='Свой фильтр';
    list=filterList(); j=find(list.K==b.airConfig.filterK,1);
    if ~isempty(j)
        name=char(list.name(j));
        range=sprintf('     Диапазон %g–%g мкм',list.dMin(j),list.dMax(j));
        if P.diameter_um(1)<list.dMin(j) || P.diameter_um(1)>list.dMax(j)
            range=[range ' · вне диапазона'];
        end
    end
end
label(.837,[name range]);
hydro='Перепад давления неизвестен';
if isfield(b,'airSummary')
    a=b.airSummary;
    fullText='';
    if isfield(a,'stagnationDropPa') && isfinite(a.stagnationDropPa)
        fullText=sprintf('     Δp полн. %.1f Па',a.stagnationDropPa);
    end
    hydro=sprintf('Δp фильтра %.3f Па     Δp стат. %.1f Па%s     Q двигателя %.3f м³/мин', ...
        a.filterPa,a.totalPa,fullText,a.motorQ);
end
label(.788,hydro);
% Попадание в короб — событие на пути частицы, его нельзя складывать с исходами.
entered=nnz(isfinite(P.box_s));
label(.734,sprintf('Вошли в короб %d из %d (%.1f %%)     У фильтра %d  ·  Масса %.4g из %.4g мг', ...
    entered,height(P),100*entered/height(P),e.filterCount,e.filterContact_mg,e.input_mg));
h=label(.67,'Улавливание фильтра, %'); h.Position(3)=.265;
input=uicontrol(fig,'Style','edit','Units','normalized','Position',[.29 .673 .105 .05], ...
    'String','','Tag','filterEfficiencyPct','Callback',@changed);
if isfinite(e.secondaryEfficiency_pct), input.String=num2str(e.secondaryEfficiency_pct,12); end
if ~e.hasFilter, input.Enable='off'; end
h=label(.67,'0–100 %. Если неизвестно, оставьте поле пустым.');
h.Position([1 3])=[.41 .575];
summary=label(.608,''); summary.FontWeight='bold'; summary.ForegroundColor=[.04 .32 .56]; summary.Tag='systemEfficiency';
details=label(.55,''); details.Tag='filterContribution';
ax=axes(fig,'Units','normalized','Position',[.089 .17 .884 .318]);
drawHistogram(ax,P,b.airConfig,e);
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[.59 .02 .194 .067], ...
    'String','Гистограмма PNG…','Callback',@saveChart);
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[.795 .02 .185 .067], ...
    'BackgroundColor',[.04 .32 .56],'ForegroundColor','w','FontWeight','bold', ...
    'String','Данные CSV…','Callback',@saveCSV);
render();
    function h=label(y,s)
        h=uicontrol(fig,'Style','text','Units','normalized','Position',[.02 y .965 .047], ...
            'HorizontalAlignment','left','FontSize',10,'String',s);
    end
    function changed(varargin)
        s=strtrim(input.String);
        pct=str2double(strrep(s,',','.'));
        if isempty(s)
            pct=NaN;
        elseif ~isreal(pct) || ~isfinite(pct) || pct<0 || pct>100
            input.String='';
            if isfinite(e.secondaryEfficiency_pct), input.String=num2str(e.secondaryEfficiency_pct,12); end
            errordlg('Введите число от 0 до 100 либо очистите поле. Сохранено предыдущее значение.','Фильтр');
            return
        end
        [P,e]=particleResults(b,pct);
        render();
    end
    function render()
        fig.UserData=e;
        b.particles=P; b.efficiency=e;
        b.options.filterEfficiencyPct=e.secondaryEfficiency_pct;
        if ~isempty(viewer) && isgraphics(viewer)
            viewer.UserData=b;
            set(findobj(viewer,'Tag','systemAtEnd'),'String',systemCaption(e));
        end
        summary.String=systemCaption(e);
        if isnan(e.systemToDate_pct)
            details.String=sprintf('Примеры при ηф = 50 %% → %.2f %%     ηф = 90 %% → %.2f %%     ηф = 99 %% → %.2f %%', ...
                e.beforeFilter_pct+e.filterContact_pct*[.5 .9 .99]);
        else
            details.String=sprintf('Оценка     Задержано %.5g мг     Прошло %.5g мг', ...
                e.filterCapturedExpected_mg,e.filterPassedExpected_mg);
        end
    end
    function saveChart(~,~)
        [file,folder]=uiputfile('*.png','Гистограмма частиц','particles.png');
        if isequal(file,0), return; end
        exportgraphics(ax,fullfile(folder,file),'Resolution',200,'BackgroundColor','white');
    end
    function saveCSV(~,~)
        [file,folder]=uiputfile('*.csv','Таблица частиц','particles.csv');
        if isequal(file,0), return; end
        writetable(coffeeExport(b),fullfile(folder,file),'Encoding','UTF-8');
    end
end

function drawHistogram(ax,P,cfg,e)
% Каждая частица входит ровно в один столбец. У фильтра считаются касания.
s=P.status;
counts=[nnz(ismember(s,["пылевыпуск","на дне"])), nnz(s=="на липком экране"), ...
    e.filterCount, nnz(ismember(s,["двигатель","устье трубы"])), ...
    nnz(s=="возврат на вход"), e.inFlow];
names=["Внизу","На экранах","У фильтра","На выходе","Возврат на вход","В потоке"];
colors=[.02 .49 .42; .37 .40 .69; .10 .41 .74; .16 .57 .68; .62 .31 .28; .89 .55 .11];
show=[true true e.hasFilter (~e.hasFilter || counts(4)>0) true true];
counts=counts(show);
positions=1:numel(counts);
bars=bar(ax,positions,counts,.62,'FaceColor','flat','EdgeColor','none');
ax.Tag='particleHistogram';
ax.FontSize=10;
bars.CData=colors(show,:);
top=max(counts);
ax.YLim=[0 top*1.28];
ax.YTick=0:max(1,ceil(top/5)):top;
ax.XLim=[.4 numel(counts)+.6];
ax.XTick=positions;
ax.XTickLabel=names(show);
ax.XTickLabelRotation=0;
ax.YGrid='on'; ax.GridAlpha=.12;
ax.Box='off';
ax.TickLength=[0 0];
ylabel(ax,'Число частиц');
title(ax,sprintf('Исходы за %g с  ·  d = %g мкм  ·  D = %g мм  ·  Qвх = %g м³/мин', ...
    e.time_s,P.diameter_um(1),cfg.Dmm,cfg.Q),'FontSize',10);
labels=compose('%d (%.1f %%)',counts(:),100*counts(:)/height(P));
text(ax,positions,counts+.035*top,labels,'HorizontalAlignment','center', ...
    'VerticalAlignment','bottom','FontSize',9,'FontWeight','bold','Interpreter','none');
end
