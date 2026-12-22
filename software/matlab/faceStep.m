function [step,side,crossed] = faceStep(weights,dx,gradient)
%1. Первое пересечение грани на отрезке движения
% dx — смещение частицы за шаг, м. На грани один из весов равен нулю.
change = dx*gradient';
toward = change < -1e-15;
distance = inf(1,4);
distance(toward) = -max(0,weights(toward))./change(toward);
[first,side] = min(distance);
crossed = first<=1;
step = min(1,first);
end
