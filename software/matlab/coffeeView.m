function fig = coffeeView(air,batch)
fig = figure('Name','ЦН-15 · Траектории частиц', ...
    'NumberTitle','off','MenuBar','none','ToolBar','figure','Tag','coffeeView');
set(fig,'Color','w','DefaultUicontrolBackgroundColor','w', ...
    'DefaultUicontrolForegroundColor',[.10 .18 .27],'DefaultUicontrolFontSize',10, ...
    'DefaultAxesXColor',[.24 .33 .41],'DefaultAxesYColor',[.24 .33 .41], ...
    'DefaultAxesZColor',[.24 .33 .41],'DefaultAxesColor','w');
fig.UserData = batch;
sz=get(groot,'ScreenSize');
fig.Position=[25 45 min(960,max(720,sz(3)-70)) min(800,max(560,sz(4)-115))];
movegui(fig,'center');
ax = axes(fig,'Units','normalized','Position',[.05 .36 .90 .55]);
hold(ax,'on');
m=air.mesh;
outer = [m.patch.walls;m.patch.inlet;m.patch.outlet;m.patch.dustOutlet];
patch(ax,'Faces',m.f(outer,:),'Vertices',1000*m.v,'FaceColor',[.55 .70 .77], ...
    'FaceAlpha',.12,'EdgeColor','none');
if isfield(m.patch,'filterFront')
    patch(ax,'Faces',m.f(m.patch.filterFront,:),'Vertices',1000*m.v, ...
        'FaceColor',[.35 .55 .63],'FaceAlpha',.28,'EdgeColor','none');
end
n=size(batch.xyz_m,3);
[sx,sy,sz]=sphere(12);
balls=gobjects(n,1); trails=gobjects(n,1);
for i=1:n
    trails(i)=plot3(ax,NaN,NaN,NaN,'Color',[.64 .39 .19],'LineWidth',.8);
    balls(i)=surf(ax,sx,sy,sz,'FaceColor',[.47 .23 .07],'EdgeColor','none', ...
        'FaceLighting','gouraud','Tag','grainSphere');
end
axis(ax,'equal'); view(ax,-35,16); grid(ax,'on'); ax.GridAlpha=.10;
xyz=1000*m.v;
margin=.035*max(max(xyz)-min(xyz));
xlim(ax,[min(xyz(:,1))-margin max(xyz(:,1))+margin]);
ylim(ax,[min(xyz(:,2))-margin max(xyz(:,2))+margin]);
zlim(ax,[min(xyz(:,3))-margin max(xyz(:,3))+margin]);
xlabel(ax,'X, мм'); ylabel(ax,'Y, мм'); zlabel(ax,'Z, мм');
camlight(ax,'headlight');
method = 'узлы U';
if isfield(batch,'useFlux') && batch.useFlux, method='потоки φ'; end
if isfield(batch,'options') && batch.options.dispersion, method=[method ' + пульсации']; end
title(ax,sprintf('%s · d = %g мкм · D = %g мм · Q = %g м³/мин · %s · поле при %g с', ...
    batch.grain.name,1e6*batch.grain.diameterM,air.cfg.Dmm,air.cfg.Q,method,batch.airTime_s),'FontSize',10);
check = uicontrol(fig,'Style','checkbox','Units','normalized','Position',[.03 .01 .44 .07], ...
    'String','Увеличить частицы','Value',1,'Callback',@showFrame,'Tag','displayScale');
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[.47 .015 .25 .065], ...
    'String','Итог по частицам','Callback',@(~,~)coffeeTable(fig.UserData,fig));
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[.74 .015 .22 .065], ...
    'String','Сохранить MAT…','Callback',@saveBatch);
playBtn=uicontrol(fig,'Style','togglebutton','Units','normalized','Position',[.03 .177 .22 .06], ...
    'BackgroundColor',[.04 .32 .56],'ForegroundColor','w','FontWeight','bold', ...
    'String','Воспроизвести','Callback',@play);
stamp=uicontrol(fig,'Style','text','Units','normalized','Position',[.27 .18 .16 .04], ...
    'HorizontalAlignment','left');
frames=numel(batch.time_s);
slider=uicontrol(fig,'Style','slider','Units','normalized','Position',[.44 .19 .52 .035], ...
    'Min',1,'Max',frames,'Value',frames,'SliderStep',[1 10]/(frames-1), ...
    'Callback',@showFrame,'Tag','grainTime');
massMg = batch.grain.massKg*1e6;
summary = uicontrol(fig,'Style','text','Units','normalized','Position',[.03 .083 .94 .085], ...
    'HorizontalAlignment','left','Tag','grainSummary');
if ~isfield(batch,'efficiency') || ~isfield(batch.efficiency,'systemMin_pct')
    [batch.particles,batch.efficiency]=particleResults(batch);
    fig.UserData=batch;
end
overall=uicontrol(fig,'Style','text','Units','normalized','Position',[.03 .245 .94 .044], ...
    'HorizontalAlignment','left','FontWeight','bold','Tag','systemAtEnd', ...
    'String',systemCaption(batch.efficiency));
hasGates = isfield(batch,'boxEntry_s') && isfield(m.patch,'filterFront');
hasPath = isfield(batch,'path_m') && ~isempty(batch.path_m{1});
showFrame();

    function showFrame(varargin)
        k=round(slider.Value);
        if k==frames, overall.Visible='on'; else, overall.Visible='off'; end
        slider.Value=k;
        now_s=batch.time_s(k);
        stamp.String=sprintf('t = %.4g с',now_s);
        radius=batch.grain.radiusMm;
        if check.Value, radius=max(2.4,radius*8); end
        current=batch.status;
        current(batch.stopTime_s>now_s)="в потоке";
        states=unique(current,'stable');
        items = strings(size(states));
        for j=1:numel(states)
            items(j)=sprintf('%s — %d',states(j),nnz(current==states(j)));
        end
        collected = nnz(ismember(current,["пылевыпуск","на дне"]));
        balance = sprintf('Внизу %.4g из %.4g мг (%.1f %%)',collected*massMg,n*massMg,100*collected/n);
        top = false(n,1);
        if hasGates
            top = batch.boxEntry_s<=now_s;
            balance = sprintf('Вошли в трубу %d/%d  ·  в короб %d/%d (синие)  ·  %s', ...
                nnz(batch.pipeEntry_s<=now_s),n,nnz(top),n,balance);
        end
        summary.String={balance;char(join(items," · "))};
        for id=1:n
            if hasPath
                line=1000*batch.path_m{id}(1:batch.pathEnd{id}(k),:);
            else
                line=1000*batch.xyz_m(1:k,:,id);
            end
            pos=line(end,:);
            color=[.65 .32 .10];
            if top(id), color=[.02 .37 .78]; end
            set(trails(id),'XData',line(:,1),'YData',line(:,2),'ZData',line(:,3),'Color',color);
            set(balls(id),'XData',pos(1)+radius*sx,'YData',pos(2)+radius*sy,'ZData',pos(3)+radius*sz,'FaceColor',color);
        end
    end
    function play(~,~)
        if ~playBtn.Value, return; end
        playBtn.String='Пауза';
        if round(slider.Value)==frames, slider.Value=1; end
        while isgraphics(fig) && playBtn.Value && round(slider.Value)<frames
            showFrame(); drawnow; pause(.025);
            if ~isgraphics(fig) || ~playBtn.Value, break; end
            slider.Value=min(frames,round(slider.Value)+1);
        end
        if isgraphics(fig)
            playBtn.Value=0; playBtn.String='Воспроизвести'; showFrame();
        end
    end
    function saveBatch(~,~)
        [file,folder]=uiputfile('*.mat','Сохранить частицы и параметры','coffee_particles.mat');
        if isequal(file,0), return; end
        data.batch=fig.UserData;
        save(fullfile(folder,file),'-struct','data');
    end
end
