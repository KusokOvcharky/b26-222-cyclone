# Сборка отчёта и материалов защиты

Главный файл отчёта — [main.tex](main.tex). Нужен XeLaTeX с пакетами geometry, fontspec, graphicx, booktabs, amsmath, tikz и fancyhdr. Проверено в TeX Live 2026 с Times New Roman. Если шрифта нет, используется Liberation Serif. Вёрстка основана на исходниках команды. Отдельный шаблон организаторов в комплект не входил.

Из каталога report выполните два прохода для обновления оглавления.

```sh
xelatex -no-pdf -interaction=nonstopmode -halt-on-error -jobname=report main.tex
xelatex -no-pdf -interaction=nonstopmode -halt-on-error -jobname=report main.tex
xdvipdfmx -o report.pdf report.xdv
```

Команды используют локальные изображения из figures и таблицы runs.tex, summary.tex, plot.tex. Порядок их обновления приведён в [инструкции](../software/README.md).

Из каталога analysis выполните

```sh
xelatex lab.tex
xelatex defense.tex
```

Для раздельной сборки XDV и PDF можно использовать те же два прохода и конвертацию, что и для отчёта, с именами lab и defense соответственно. В lab.pdf входят план, бланк, выступление и вопросы. В defense.pdf включены только выступление и вопросы с собственной нумерацией.
