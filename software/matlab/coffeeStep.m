function [dt,face,dx,v] = coffeeStep(w,G,v0,eq,tau,dt)
% На шаге заморожены газ и коэффициент сопротивления. Ищем первое
% пересечение с гранью вдоль экспоненциальной траектории, а не хорды.
a = -expm1(-dt/tau);
dx = eq*dt+(v0-eq)*(tau*a);
v = v0+(eq-v0)*a;
first = inf;
face = 0;
initial = v0*G';
limit = eq*G';
last = w+dx*G';
for j=1:4
    hi = dt;
    b = initial(j);
    c = limit(j);
    if b<0 && c>0
        % Даже при положительном весе на конце возможен выход и возврат.
        tm = tau*log1p(-b/c);
        if tm<hi
            hi = tm;
            last(j) = w(j)+c*hi+(b-c)*tau*(-expm1(-hi/tau));
        end
    end
    if last(j)>=0 || (b>=0 && c>=0), continue; end
    lo = 0;
    % Секущая с уточнением по Ньютону в скобке [lo,hi].
    weight = max(w(j),0);
    h = hi*weight/(weight-last(j));
    if b>0 && c<0
        lo = tau*log1p(-b/c);
        h = hi;
    end
    for iter=1:40
        f = -expm1(-h/tau);
        value = weight+c*h+(b-c)*tau*f;
        if abs(value)<1e-13 || hi-lo<1e-15, break; end
        if value>0, lo=h; else, hi=h; end
        h = h-value/(b+(c-b)*f);
        if ~(lo<h && h<hi), h=(lo+hi)/2; end
    end
    if h<first, first=h; face=j; end
end
if face>0
    dt = first;
    a = -expm1(-dt/tau);
    dx = eq*dt+(v0-eq)*(tau*a);
    v = v0+(eq-v0)*a;
end
end
