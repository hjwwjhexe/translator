# frozen_string_literal: true

# Конвертер в обратную польскую запись
class OPNConverter
  attr_reader :opn
  
  def initialize(tokens, tables)
    @tokens = tokens    # Массив токенов из лексического анализатора
    @tables = tables    # Таблицы лексем
    @opn = []          # Результирующая ОПЗ
    @stack = []        # Стек операций
    
    # Таблица приоритетов
    @priorities = load_priorities
    
    # Счётчики для генерации меток
    @label_counter = 0
    @temp_var_counter = 0
    
    # Стек меток для условных операторов
    @label_stack = []
    
    # Текущая позиция в списке токенов
    @pos = 0
  end
  
  def load_priorities
    priorities = {}
    
    begin
      File.readlines('data/priorities.txt').each do |line|
        line = line.strip
        next if line.empty? || line.start_with?('#')
        
        parts = line.split(' ', 2)
        next if parts.length < 2
        
        op = parts[0]
        priority = parts[1].to_i
        
        # Специальная обработка для \n
        if op == '\\n'
          priorities["\n"] = priority
        else
          priorities[op] = priority
        end
      end
    rescue Errno::ENOENT
      # Приоритеты по умолчанию
      priorities = {
        '(' => 0, '[' => 0, 'АЭМ' => 0, 'Ф' => 0, 'def' => 0,
        ')' => 1, ']' => 1, ',' => 1, "\n" => 1, 'else' => 1,
        '=' => 2,
        '<' => 6, '>' => 6, '==' => 6, '!=' => 6, '<=' => 6, '>=' => 6,
        '+' => 7, '-' => 7,
        '*' => 8, '/' => 8,
        '**' => 9,
        ':' => 10, 'if' => 10, 'while' => 10, 'return' => 10
      }
    end
    
    priorities
  end
  
  def get_priority(token)
    value = token[:value]
    @priorities[value] || 100  # 100 для неизвестных
  end
  
  def generate_label
    @label_counter += 1
    "M#{@label_counter}"
  end
  
  def convert
    @pos = 0
    
    while @pos < @tokens.length
      token = @tokens[@pos]
      
      case token[:type]
      when 'I', 'N', 'C'
        # Операнды сразу в выход
        process_operand(token)
      when 'W'
        # Служебные слова
        process_keyword(token)
      when 'O'
        # Операции
        process_operation(token)
      when 'R'
        # Разделители
        process_delimiter(token)
      when 'INDENT'
        # Токены для отслеживания блоков (INDENT/DEDENT)
        # Пропускаем, они нужны только для лексического анализа структуры
        process_indent_dedent(token)
      end
      
      @pos += 1
    end
    
    # Выталкиваем оставшиеся операции
    while !@stack.empty?
      op = @stack.pop
      @opn << op unless ['(', ')', '[', ']'].include?(op[:value])
    end
    
    @opn
  end
  
  private
  
  def process_operand(token)
    # Операнды сразу в выход
    @opn << token
  end
  
  def process_indent_dedent(token)
    # INDENT и DEDENT токены - служебные для отслеживания структуры блоков
    # Они не включаются в ОПЗ, но могут использоваться для отладки
    # В принципе, можно их сохранить в комментариях для отладки
    case token[:value]
    when 'INDENT'
      # Начало блока
    when 'DEDENT'
      # Конец блока
    end
  end
  
  def process_keyword(token)
    keyword = token[:value]
    
    case keyword
    when 'def'
      process_def
    when 'if'
      process_if
    when 'else'
      process_else
    when 'while'
      process_while
    when 'return'
      process_return
    end
  end
  
  def process_operation(token)
    op_value = token[:value]
    
    if op_value == ':'
      process_colon
      return
    end
    
    # Алгоритм Дейкстры
    while !@stack.empty?
      top = @stack[-1]
      top_priority = get_priority(top)
      cur_priority = get_priority(token)
      
      if top_priority >= cur_priority && !['(', '['].include?(top[:value])
        @opn << @stack.pop
      else
        break
      end
    end
    
    @stack << token
  end
  
  def process_delimiter(token)
    delim = token[:value]
    
    case delim
    when '('
      process_open_paren
    when ')'
      process_close_paren
    when '['
      process_open_bracket
    when ']'
      process_close_bracket
    when ','
      process_comma
    when '\\n', "\n"
      # Переводы строк игнорируем
    end
  end
  
  def process_open_paren
    # Проверяем - вызов функции или просто скобки
    if !@opn.empty? && @opn[-1][:type] == 'I'
      func_name = @opn.pop
      @stack << { type: 'Ф', value: 'Ф', count: 1, func_name: func_name }
    else
      @stack << { type: 'R', value: '(' }
    end
  end
  
  def process_close_paren
    # Выталкиваем до ( или Ф
    while !@stack.empty?
      top = @stack[-1]
      
      if top[:value] == '('
        @stack.pop
        break
      elsif top[:type] == 'Ф'
        func_op = @stack.pop
        @opn << func_op[:func_name]
        @opn << { type: 'OP', value: "#{func_op[:count]}Ф" }
        break
      else
        @opn << @stack.pop
      end
    end
  end
  
  def process_open_bracket
    # Индексирование массива
    if !@opn.empty? && @opn[-1][:type] == 'I'
      array_name = @opn.pop
      @stack << { type: 'АЭМ', value: 'АЭМ', count: 2, array_name: array_name }
    else
      @stack << { type: 'R', value: '[' }
    end
  end
  
  def process_close_bracket
    # Выталкиваем до АЭМ
    while !@stack.empty?
      top = @stack[-1]
      
      if top[:type] == 'АЭМ'
        aem_op = @stack.pop
        @opn << aem_op[:array_name]
        @opn << { type: 'OP', value: "#{aem_op[:count]}АЭМ" }
        break
      elsif top[:value] == '['
        @stack.pop
        break
      else
        @opn << @stack.pop
      end
    end
  end
  
  def process_comma
    # Выталкиваем до ближайшей ( или [ или Ф/АЭМ
    while !@stack.empty?
      top = @stack[-1]
      
      if ['(', '['].include?(top[:value])
        break
      elsif ['Ф', 'АЭМ'].include?(top[:type])
        top[:count] += 1
        break
      else
        @opn << @stack.pop
      end
    end
  end
  
  def process_colon
    # Двоеточие завершает условие или заголовок
    while !@stack.empty?
      top = @stack[-1]
      break if ['if', 'while', 'def', 'else'].include?(top[:value])
      @opn << @stack.pop
    end
  end
  
  def process_def
    # def function_name(params):
    @pos += 1
    return if @pos >= @tokens.length
    
    func_name = @tokens[@pos]
    
    # Пропускаем параметры
    paren_count = 0
    while @pos < @tokens.length
      token = @tokens[@pos]
      paren_count += 1 if token[:value] == '('
      paren_count -= 1 if token[:value] == ')'
      break if paren_count == 0 && token[:value] == ')'
      @pos += 1
    end
    
    # Генерируем НП
    @opn << func_name
    @opn << { type: 'OP', value: '1' }     # Уровень
    @opn << { type: 'OP', value: '1' }     # Номер
    @opn << { type: 'OP', value: 'НП' }
  end
  
  def process_if
    # if condition:
    label = generate_label
    @label_stack << { type: 'if', label: label }
    @stack << { type: 'W', value: 'if', label: label }
  end
  
  def process_else
    # else:
    if !@label_stack.empty? && @label_stack[-1][:type] == 'if'
      old_label = @label_stack[-1][:label]
      new_label = generate_label
      
      # M2 БП
      @opn << { type: 'LBL', value: new_label }
      @opn << { type: 'OP', value: 'БП' }
      
      # M1:
      @opn << { type: 'LBL', value: "#{old_label}:" }
      
      @label_stack[-1] = { type: 'else', label: new_label }
    end
  end
  
  def process_while
    # while condition:
    start_label = generate_label
    end_label = generate_label
    
    # M1:
    @opn << { type: 'LBL', value: "#{start_label}:" }
    
    @label_stack << {
      type: 'while',
      start_label: start_label,
      end_label: end_label
    }
    
    @stack << {
      type: 'W',
      value: 'while',
      start_label: start_label,
      end_label: end_label
    }
  end
  
  def process_return
    # return expression
    # Просто продолжаем обработку
  end
  
  public
  
  def print_opn
    puts "\n=== ОБРАТНАЯ ПОЛЬСКАЯ ЗАПИСЬ ==="
    @opn.each_with_index do |token, i|
      case token[:type]
      when 'I', 'N', 'C'
        puts "#{(i + 1).to_s.rjust(3)}. #{token[:type]}#{token[:code]} (#{token[:value]})"
      when 'W'
        puts "#{(i + 1).to_s.rjust(3)}. W#{token[:code]} (#{token[:value]})"
      when 'O'
        puts "#{(i + 1).to_s.rjust(3)}. O#{token[:code]} (#{token[:value]})"
      when 'OP', 'LBL'
        puts "#{(i + 1).to_s.rjust(3)}. #{token[:value]}"
      else
        puts "#{(i + 1).to_s.rjust(3)}. #{token}"
      end
    end
  end
  
  def save_opn(filename)
    File.open(filename, 'w') do |f|
      f.puts "# Обратная польская запись"
      f.puts "# Формат: элементы разделены пробелами"
      f.puts
      
      line = []
      @opn.each do |token|
        case token[:type]
        when 'I', 'N', 'C'
          line << "#{token[:type]}#{token[:code]}"
        when 'W'
          line << "W#{token[:code]}"
        when 'O'
          line << "O#{token[:code]}"
        when 'OP', 'LBL'
          line << token[:value]
        else
          line << token.to_s
        end
      end
      
      f.puts line.join(' ')
    end
  end
end