#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Собирает игру «Турбо-Завтрак» нужного этапа в один файл, который открывается двойным щелчком.

    python3 sobrat.py 1 --set player=Али --set paint=cobalt       этап 1 -> turbo-zavtrak.html
    python3 sobrat.py 2 --iz turbo-zavtrak.html                   этап 2, настройки и добавки ученика взять из прошлого файла
    python3 sobrat.py 4 --iz old.html --out new.html --set nitro=2
    python3 sobrat.py 8 --iz turbo-zavtrak.html --dobavki moi.js  вложить свой код в блок «МОИ ДОБАВКИ»

Что делает:
  1. берёт страницу этапа (1-mashinka.html ... 8-konstruktor.html) из своей папки;
  2. вкладывает в неё движок dvizhok.js, чтобы получился один самостоятельный файл;
  3. с ключом --iz переносит из прошлого файла ученика блок GAME (пульт) и блок «МОИ ДОБАВКИ»;
  4. с ключом --set меняет настройки в пульте. Настройку, которой на этом этапе ещё нет,
     запоминает в строке «ОТЛОЖЕНО» и впишет сама, когда дойдёт до нужного этапа;
  5. с ключом --dobavki кладёт в блок «МОИ ДОБАВКИ» код из файла (целиком заменяет блок).
Код игры не трогает.
"""
import argparse
import os
import re
import sys

for stream in (sys.stdout, sys.stderr):  # русские буквы в ответе не должны ронять сборку ни в одной консоли
    try:
        stream.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass

HERE = os.path.dirname(os.path.abspath(__file__))
LAST = 8
ENGINE_TAG = '<script src="dvizhok.js"></script>'
PULT_START = 'const GAME = {'
LATER = '// ОТЛОЖЕНО до следующих этапов: '
EXTRA_START = '// МОИ-ДОБАВКИ-НАЧАЛО'
EXTRA_END = '// МОИ-ДОБАВКИ-КОНЕЦ'
# строка пульта:   ключ: значение,   // пояснение
# значение, которое точно не сломает игру: текст в кавычках, число или true/false
GOOD = re.compile(r'''^("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|-?\d+(\.\d+)?|true|false)$''')
LINE = re.compile(r'''^(\s*)(\w+)(:\s*)("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|[^,/]*?)(\s*,?)(\s*)(//.*)?$''')


def read(path):
    with open(path, encoding='utf-8') as f:
        return f.read().replace('\r\n', '\n')


def stage_file(number):
    for name in sorted(os.listdir(HERE)):
        if re.match(r'^%d-.*\.html$' % number, name):
            return os.path.join(HERE, name)
    sys.exit('Нет страницы этапа %d в папке %s' % (number, HERE))


def pult_bounds(lines):
    """Номера строк пульта: после «const GAME = {» и до «};»."""
    start = next((i for i, l in enumerate(lines) if l.strip() == PULT_START), None)
    if start is None:
        return None
    end = next((i for i in range(start + 1, len(lines)) if lines[i].strip() == '};'), None)
    return (start + 1, end) if end else None


def pult_values(text):
    lines = text.split('\n')
    bounds = pult_bounds(lines)
    values = {}
    if bounds:
        for line in lines[bounds[0]:bounds[1]]:
            m = LINE.match(line)
            if m and not line.strip().startswith('//') and GOOD.match(m.group(4).strip()):
                values[m.group(2)] = m.group(4).strip()
    return values


def later_values(text):
    """Настройки, отложенные до следующих этапов (строка «ОТЛОЖЕНО» под пультом)."""
    for line in text.split('\n'):
        if line.strip().startswith(LATER):
            pairs = re.split(r';\s+(?=\w+=)', line.strip()[len(LATER):])
            found = dict(p.split('=', 1) for p in pairs if '=' in p)
            return {k: v for k, v in found.items() if GOOD.match(v)}
    return {}


def set_pult(text, values, note):
    """Вписывает значения в пульт. Возвращает текст и то, чему на этом этапе места ещё нет."""
    lines = text.split('\n')
    bounds = pult_bounds(lines)
    if not bounds:
        sys.exit('В странице этапа не найден блок GAME')
    left = dict(values)
    for i in range(bounds[0], bounds[1]):
        m = LINE.match(lines[i])
        if not m or lines[i].strip().startswith('//'):
            continue
        key = m.group(2)
        if key not in left:
            continue
        new = left.pop(key)
        if new != m.group(4).strip():
            note.append('%s=%s' % (key, new))
        # пояснение остаётся на своём месте, если значение не длиннее старого
        pad = max(1, len(m.group(4)) + len(m.group(6)) - len(new)) if m.group(7) else 0
        lines[i] = m.group(1) + key + m.group(3) + new + ',' + ' ' * pad + (m.group(7) or '')
    if left:
        lines.insert(bounds[1] + 1, LATER + '; '.join('%s=%s' % kv for kv in left.items()))
    return '\n'.join(lines), left


def typed(raw, sample):
    """Значение из --set: текстовые настройки берём в кавычки, числа и true/false оставляем как есть."""
    raw = raw.strip()
    if sample.startswith(('"', "'")):
        return '"%s"' % raw.strip('"\'').replace('\\', '').replace('"', "'")
    if sample in ('true', 'false'):
        if raw in ('true', 'false'):
            return raw
        sys.exit('Значение «%s» не подходит: здесь нужно true или false' % raw)
    if re.match(r'^-?\d+(\.\d+)?$', raw):
        return raw
    sys.exit('Значение «%s» не подходит: здесь нужно число, например 1.3' % raw)


def extras(text):
    a, b = text.find(EXTRA_START), text.find(EXTRA_END)
    if a < 0 or b < a:
        return ''
    return text[a + len(EXTRA_START):b].strip('\n')


def main():
    p = argparse.ArgumentParser(description='Собрать «Турбо-Завтрак» нужного этапа в один файл')
    p.add_argument('etap', type=int, help='номер этапа, от 1 до %d' % LAST)
    p.add_argument('--iz', help='прошлый файл ученика: из него переедут пульт и добавки')
    p.add_argument('--out', default='turbo-zavtrak.html', help='куда сохранить (по умолчанию turbo-zavtrak.html)')
    p.add_argument('--set', action='append', default=[], metavar='ключ=значение', help='поменять настройку в пульте')
    p.add_argument('--dobavki', help='файл со своим кодом для блока «МОИ ДОБАВКИ»')
    a = p.parse_args()
    if not 1 <= a.etap <= LAST:
        sys.exit('Этапы бывают от 1 до %d' % LAST)

    page = read(stage_file(a.etap))
    engine = read(os.path.join(HERE, 'dvizhok.js')).strip()
    known = pult_values(read(stage_file(LAST)))  # все настройки, какие бывают, с обычными значениями
    if ENGINE_TAG not in page:
        sys.exit('В странице этапа нет места для движка')

    values, mine = {}, ''
    if a.iz:
        old = read(a.iz)
        values.update(later_values(old))
        values.update(pult_values(old))
        mine = extras(old)
    for item in a.set:
        if '=' not in item:
            sys.exit('Пиши так: --set ключ=значение')
        key, raw = item.split('=', 1)
        key = key.strip()
        if key not in known:
            sys.exit('Нет настройки «%s». Бывают: %s' % (key, ', '.join(known)))
        values[key] = typed(raw, known[key])
    values = {k: v for k, v in values.items() if k in known}

    changed = []
    page, later = set_pult(page, values, changed)

    if a.dobavki:
        mine = read(a.dobavki).strip('\n')
    if EXTRA_START in mine or EXTRA_END in mine or '</script' in mine.lower():
        sys.exit('В своих добавках не должно быть строк-меток и тега </script>')
    if mine.strip():
        start = page.find(EXTRA_START) + len(EXTRA_START)
        page = page[:start] + '\n' + mine + '\n' + page[page.find(EXTRA_END):]

    page = page.replace(ENGINE_TAG, '<script>\n' + engine + '\n    </script>', 1)
    with open(a.out, 'w', encoding='utf-8', newline='\n') as f:
        f.write(page)

    print('Готово: %s (этап %d из %d, %d КБ)' % (a.out, a.etap, LAST, os.path.getsize(a.out) // 1024))
    print('Пульт: ' + ', '.join('%s=%s' % kv for kv in pult_values(page).items()))
    if changed:
        print('Не как в исходной игре: ' + ', '.join(changed))
    if later:
        print('Отложено до следующих этапов: ' + ', '.join('%s=%s' % kv for kv in later.items()))
    if mine.strip():
        print('Свои добавки: %d строк' % len(mine.split('\n')))


if __name__ == '__main__':
    main()
