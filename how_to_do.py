#how to do
#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
Улучшенный лексический анализатор с поддержкой отступов Python
Генерирует токены INDENT и DEDENT для обозначения блоков
"""

from test_lexer import Lexer, LexemeTables

class PythonLexer(Lexer):
    """Лексер с поддержкой отступов Python"""
    
    def __init__(self):
        super().__init__()
        self.indent_stack = [0]  # Стек уровней отступов
        self.at_line_start = True  # Флаг начала строки
        self.pending_dedents = 0   # Сколько DEDENT нужно выдать
    
    def analyze(self, source_code):
        """Анализ с обработкой отступов"""
        # Разбиваем на строки, сохраняя информацию о переводах строк
        lines = source_code.split('\n')
        
        for line_num, line in enumerate(lines, 1):
            self.line = line_num
            
            # Пропускаем пустые строки и комментарии
            stripped = line.lstrip()
            if not stripped or stripped.startswith('#'):
                continue
            
            # Вычисляем отступ
            indent_level = len(line) - len(stripped)
            
            # Обработка изменения отступа
            self._process_indent(indent_level)
            
            # Анализируем саму строку
            self._analyze_line(stripped)
        
        # В конце файла закрываем все блоки
        while len(self.indent_stack) > 1:
            self.indent_stack.pop()
            self.tokens.append({
                'type': 'DEDENT',
                'code': 0,
                'value': 'DEDENT'
            })
        
        return self.tokens
    
    def _process_indent(self, indent_level):
        """Обработка изменения уровня отступа"""
        current_indent = self.indent_stack[-1]
        
        if indent_level > current_indent:
            # Увеличение отступа - начало блока
            self.indent_stack.append(indent_level)
            self.tokens.append({
                'type': 'INDENT',
                'code': 0,
                'value': 'INDENT'
            })
            print(f"  → INDENT (уровень {len(self.indent_stack) - 1})")
        
        elif indent_level < current_indent:
            # Уменьшение отступа - конец блока(ов)
            while self.indent_stack[-1] > indent_level:
                self.indent_stack.pop()
                self.tokens.append({
                    'type': 'DEDENT',
                    'code': 0,
                    'value': 'DEDENT'
                })
                print(f"  → DEDENT (уровень {len(self.indent_stack) - 1})")
            
            if self.indent_stack[-1] != indent_level:
                self._error(f"Неправильный отступ: {indent_level}")
    
    def _analyze_line(self, line):
        """Анализ одной строки (без отступа)"""
        # Используем базовый анализатор
        super().analyze(line)
    
    def print_tokens_with_blocks(self):
        """Вывод токенов с выделением блоков"""
        print("\n=== ТОКЕНЫ С БЛОКАМИ ===")
        indent_level = 0
        
        for i, token in enumerate(self.tokens, 1):
            if token['type'] == 'INDENT':
                indent_level += 1
                print(f"{i:3}. {'  ' * indent_level}>>> НАЧАЛО БЛОКА")
            elif token['type'] == 'DEDENT':
                print(f"{i:3}. {'  ' * indent_level}<<< КОНЕЦ БЛОКА")
                indent_level -= 1
            elif token['type'] in ('I', 'N', 'C'):
                print(f"{i:3}. {'  ' * indent_level}{token['type']}{token['code']} ({token['value']})")
            elif token['type'] == 'W':
                print(f"{i:3}. {'  ' * indent_level}W{token['code']} ({token['value']})")
            elif token['type'] == 'O':
                print(f"{i:3}. {'  ' * indent_level}O{token['code']} ({token['value']})")
            elif token['type'] == 'R':
                display = token['value'] if token['value'] != '\n' else '\\n'
                print(f"{i:3}. {'  ' * indent_level}R{token['code']} ({display})")


def demonstrate_indent_tracking():
    """Демонстрация отслеживания блоков"""
    
    code = """def add(a, b):
    result = a + b
    return result

def main():
    x = 10
    y = 20
    sum = add(x, y)
    
    if sum > 25:
        result = sum * 2
    else:
        result = sum
    
    return result"""
    
    print("=" * 70)
    print("ДЕМОНСТРАЦИЯ ОТСЛЕЖИВАНИЯ БЛОКОВ В PYTHON")
    print("=" * 70)
    
    print("\nИсходный код:")
    print("-" * 70)
    print(code)
    print("-" * 70)
    
    # Стандартный лексер (без отступов)
    print("\n1. СТАНДАРТНЫЙ ЛЕКСЕР (игнорирует отступы):")
    print("-" * 70)
    
    standard_lexer = Lexer()
    standard_lexer.analyze(code)
    
    # Считаем переводы строк
    newline_count = sum(1 for t in standard_lexer.tokens if t['value'] == '\\n')
    print(f"✓ Найдено токенов: {len(standard_lexer.tokens)}")
    print(f"  Из них переводов строк (R6): {newline_count}")
    print(f"  ❌ НЕТ информации о блоках!")
    
    # Улучшенный лексер (с отступами)
    print("\n2. УЛУЧШЕННЫЙ ЛЕКСЕР (отслеживает блоки):")
    print("-" * 70)
    
    # TODO: Реализовать PythonLexer
    # python_lexer = PythonLexer()
    # python_lexer.analyze(code)
    
    print("\n3. КАК ЭТО ДОЛЖНО РАБОТАТЬ:")
    print("-" * 70)
    
    explanation = """
def add(a, b):        # W1 I1 R1 I2 R5 I3 R2 O13
    result = a + b    # >>> INDENT (начало блока функции add)
                      # I4 O12 I2 O1 I3
    return result     # W5 I4
                      # <<< DEDENT (конец блока функции add)

def main():           # W1 I5 R1 R2 O13
    x = 10            # >>> INDENT (начало блока функции main)
                      # I6 O12 N1
    if sum > 25:      # W2 I8 O7 N3 O13
        result = ...  # >>> INDENT (начало блока if)
                      # ...
                      # <<< DEDENT (конец блока if)
    else:             # W3 O13
        result = ...  # >>> INDENT (начало блока else)
                      # ...
                      # <<< DEDENT (конец блока else)
    return result     # W5 I4
                      # <<< DEDENT (конец блока main)
"""
    print(explanation)
    
    print("\n4. ПОЧЕМУ ЭТО ВАЖНО:")
    print("-" * 70)
    print("""
• Без INDENT/DEDENT невозможно определить границы блоков
• Два R6 (\\n) подряд НЕ означают конец блока
• Пустая строка внутри функции != конец функции
• Только уменьшение отступа означает конец блока

ПРИМЕР ПРОБЛЕМЫ:
def func():
    line1
    line2
R6  ← просто конец строки
R6  ← пустая строка, НО блок продолжается!
    line3  ← всё ещё внутри func()

def func2():  ← ВОТ ЗДЕСЬ блок func() закончился (отступ = 0)
""")


if __name__ == '__main__':
    demonstrate_indent_tracking()