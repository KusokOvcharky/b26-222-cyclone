function s=systemCaption(e)
if e.complete, flag='Итог'; else, flag='Предварительно'; end
if isnan(e.systemToDate_pct)
    s=sprintf('%s · Эффективность системы %.2f–%.2f %%     Вклад фильтра 0–%.2f п. п.', ...
        flag,e.systemMin_pct,e.systemMax_pct,e.filterContact_pct);
else
    s=sprintf('%s · Эффективность системы %.2f %%     Вклад фильтра +%.2f п. п.', ...
        flag,e.systemToDate_pct,e.filterGain_pp);
end
end
