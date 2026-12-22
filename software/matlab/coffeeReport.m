function fig = coffeeReport()
root = fileparts(mfilename('fullpath'));
data = readtable(fullfile(root,'analysis60','study.csv'),'TextType','string');
base = data(data.model=="base",:);
r = cycloneResult(fullfile(root,'runs','D060_Q150_20261209_164930_coarse'));
g = jsondecode(fileread(fullfile(r.folder,'geometry','geometry.json')));
small = coffeeParticles(r,.001,'coffee',12,.2);
large = coffeeParticles(r,.0535,'coffee',12,.2);
id = find(isfinite(small.boxEntry_s) & large.status=="в потоке" ...
    & squeeze(large.xyz_m(end,3,:))<g.z_pipe_lip_m,1);
assert(~isempty(id),'Не найдена пара для сравнения.');
fig=figure('Color','w','Name','ЦН-15 · Проверка переноса','NumberTitle','off', ...
    'Units','pixels','Position',[20 30 1190 685],'MenuBar','none','ToolBar','none');
ink=[.10 .18 .27]; muted=[.33 .40 .46]; pale=[.89 .92 .94];
blue=[.02 .37 .73]; orange=[.78 .32 .06]; green=[.02 .52 .46];
label(.04,.915,.92,.065,'Унос частиц в верхний короб',21,ink,'bold');
label(.04,.857,.94,.055,'ЦН-15   /   D = 60 мм   /   Q на входе 1,5 м³/мин   /   поле воздуха на 10-й секунде   /   полёт 0,2 с',12,muted,'normal');
label(.04,.768,.36,.065,'Траектории в проекции XZ',14,ink,'bold');
label(.43,.768,.53,.065,'Вошли в короб за 0,2 с',14,ink,'bold');
label(.04,.724,.16,.045,'●  2 мкм',12,blue,'bold');
label(.18,.724,.19,.045,'●  107 мкм',12,orange,'bold');
label(.43,.724,.54,.045,'По 96 частиц каждого диаметра',11,muted,'normal');
a=axes(fig,'Position',[.035 .13 .345 .56]); hold(a,'on'); axis(a,'equal'); axis(a,'off');
xlim(a,[-200 110]); ylim(a,[-12 350]);
D=g.D_m*1000; lid=1000*g.z_lid_m; lip=1000*g.z_pipe_lip_m;
pipe=g.d_m*500; floorZ=g.boxFloor_m*1000; outlet=1000*g.outletX_m;
roof=floorZ+1000*g.boxHeight_m; wall=[.31 .41 .49];
for sign=[-1 1]
    plot(a,sign*[12 30 30 pipe pipe],[0 120 lid lid lip],'Color',wall,'LineWidth',1.45);
    plot(a,sign*[pipe pipe],[lid 1000*g.H_m],'Color',wall,'LineWidth',1.45);
end
plot(a,[-pipe outlet outlet 37.5 37.5 pipe], ...
    [floorZ floorZ roof roof floorZ floorZ],'Color',wall,'LineWidth',1.45);
x=.625*D-D*[1 1.9 2.8]-1.5;
for j=1:3
    z=floorZ+15*(j==2);
    plot(a,x(j)*[1 1],[z z+D],'Color',muted,'LineWidth',2.4);
end
plot(a,1000*g.filterX_m*[1 1],[floorZ roof],'Color',green,'LineWidth',3);
for j=[g.z_inlet_floor_m,g.z_inlet_top_m]
    plot(a,[30 36],1000*j*[1 1],'Color',wall,'LineWidth',1.45);
end
drawPath(large.path_m{id},orange);
drawPath(small.path_m{id},blue);
text(a,43,229,'Вход','FontSize',10,'Color',muted);
text(a,-180,244,'Короб с экранами','FontSize',10,'Color',muted);
text(a,-184,lip,'Вход в трубу','FontSize',10,'Color',muted);
plot(a,[-83 -19],[lip lip],':','Color',muted);
text(a,0,-10,'Пылевыпуск','HorizontalAlignment','center','Color',muted,'FontSize',10);
ax=axes(fig,'Position',[.43 .143 .535 .55]); axis(ax,'off'); hold(ax,'on');
xlim(ax,[0 136]); ylim(ax,[.4 8.6]);
for j=1:height(base)
    y=9-j; pct=base.box_pct(j); count=base.enteredBox(j);
    text(ax,0,y,sprintf('%g мкм',base.diameter_um(j)),'FontSize',11,'Color',ink);
    rectangle(ax,'Position',[22 y-.23 78 .46],'FaceColor',pale,'EdgeColor','none');
    if pct>0
        rectangle(ax,'Position',[22 y-.23 78*pct/100 .46],'FaceColor',blue,'EdgeColor','none');
    end
    v=sprintf('%d   (%.1f %%)',count,pct);
    text(ax,104,y,strrep(v,'.',','),'Color',ink,'FontSize',11,'FontWeight','bold');
end
label(.04,.024,.925,.066,'Все 96 частиц диаметром 107 мкм остались в потоке. Их итоговый сбор неизвестен.',11,ink,'bold');
    function drawPath(path,c)
        plot(a,1000*path(:,1),1000*path(:,3),'-','Color',c,'LineWidth',.85);
        plot(a,1000*path(end,1),1000*path(end,3),'o','MarkerSize',5,'MarkerEdgeColor','w','MarkerFaceColor',c);
    end
    function label(x,y,w,h,str,pt,c,weight)
        annotation(fig,'textbox',[x y w h],'String',str,'EdgeColor','none', ...
            'VerticalAlignment','middle','FontName','Arial','FontSize',pt,'FontWeight',weight, ...
            'Color',c,'Margin',0,'Interpreter','none');
    end
end
