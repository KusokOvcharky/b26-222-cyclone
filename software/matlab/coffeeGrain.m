function g = coffeeGrain(radiusMm,material)
% Плотность отдельной частицы. Значения для насыпного слоя здесь неприменимы.
validateattributes(radiusMm,{'numeric'},{'real','scalar','finite','positive'});
switch string(material)
    case "coffee"
        density = 600; % cyclone_case.pdf, стр. 15–16, растворимый кофе
        name = "Кофе";
    case "buckwheat"
        % Округление измерений 1111–1137 кг/м³ для зерна гречихи.
        % https://pub.isae.in/index.php/jae/article/view/373
        density = 1125;
        name = "Гречка";
    otherwise
        error('Выберите кофе или гречку.');
end
g.material = string(material);
g.name = name;
g.radiusMm = radiusMm;
g.diameterM = 2*radiusMm/1000;
g.densityKgM3 = density;
g.massKg = (4*pi/3)*density*(radiusMm/1000)^3;
assert(isfinite(g.massKg) && g.massKg>0,'Проверьте радиус частицы.');
end
