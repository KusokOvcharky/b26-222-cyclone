function run = coffeePanel(parent,getAir)
label([.025 .815 .22 .14],'Материал');
label([.30 .815 .18 .14],'Радиус, мм');
label([.53 .815 .21 .14],'Частиц');
label([.76 .815 .22 .14],'Время, с');
material = input('popupmenu',[.025 .66 .24 .14],{'Кофе','Гречка'},'grainMaterial');
radius = input('edit',[.30 .66 .16 .14],'0,25','grainRadius');
count = input('edit',[.53 .66 .16 .14],'12','grainCount');
duration = input('edit',[.76 .66 .16 .14],'0,2','grainDuration');
diameters = [500 107 29 229 1 2 5 10];
presets = input('popupmenu',[.025 .46 .46 .15], ...
    {'500 мкм','107 мкм · пример из задания','29 мкм','229 мкм', ...
     '1 мкм · контроль','2 мкм · контроль','5 мкм · контроль','10 мкм · контроль', ...
     'Свой диаметр'},'grainPreset');
presets.Callback = @setDiameter;
fluct = uicontrol(parent,'Style','checkbox','Units','normalized','Position',[.53 .46 .46 .15], ...
    'String','Пульсации (k, ω)','Value',0,'Tag','grainDispersion');
mass = label([.025 .26 .965 .16],'');
mass.Tag='grainMass'; mass.FontSize=9;
run = uicontrol(parent,'Style','pushbutton','Units','normalized','Position',[.025 .035 .41 .20], ...
    'BackgroundColor',[.04 .32 .56],'ForegroundColor','w','FontWeight','bold', ...
    'String','Показать траектории','FontSize',9,'Tag','traceGrains','Callback',@simulate);
info = label([.46 .04 .52 .15],'Поле воздуха фиксировано');
material.Callback=@massChanged;
radius.Callback=@massChanged;
massChanged();

    function h = label(pos,s)
        h = uicontrol(parent,'Style','text','Units','normalized','Position',pos, ...
            'HorizontalAlignment','left','String',s);
    end
    function h = input(style,pos,s,tag)
        h = uicontrol(parent,'Style',style,'Units','normalized','Position',pos,'String',s,'Tag',tag);
    end
    function n = number(h)
        n = str2double(strrep(h.String,',','.'));
    end
    function g = selected()
        kinds = ["coffee","buckwheat"];
        g = coffeeGrain(number(radius),kinds(material.Value));
    end
    function setDiameter(varargin)
        if presets.Value<=numel(diameters)
            radius.String = strrep(num2str(diameters(presets.Value)/2000,12),'.',',');
            massChanged();
        else
            uicontrol(radius);
        end
    end
    function massChanged(varargin)
        try
            g = selected();
            d = g.diameterM*1e6;
            idx = find(abs(diameters-d)<1e-8,1);
            if isempty(idx), idx=numel(diameters)+1; end
            presets.Value = idx;
            mass.String = sprintf('d = %g мкм     ρ = %.0f кг/м³     m = %.4g мг', ...
                d,g.densityKgM3,g.massKg*1e6);
        catch
            mass.String = 'Введите положительный радиус в миллиметрах.';
        end
    end
    function simulate(~,~)
        air = getAir();
        if isempty(air), return; end
        message = info.String;
        info.String='Рассчитываются траектории…';
        run.Enable='off'; drawnow nocallbacks;
        try
            g = selected();
            b = coffeeParticles(air,g.radiusMm,g.material,number(count),number(duration), ...
                dispersion=logical(fluct.Value));
            viewer=coffeeView(air,b);
            coffeeTable(b,viewer);
        catch err
            errordlg(err.message,'Частицы','modal');
        end
        if isgraphics(run), run.Enable='on'; info.String=message; end
    end
end
