# frozen_string_literal: true

require_relative 'tables'

# Лексический анализатор для Python
class Lexer
  attr_reader :tokens, :tables
  
  def initialize
    @tables = LexemeTables.new
    @tokens = []
    @buffer = ''
    @line = 1
    @column = 1
    @indent_stack = [0]  # Стек уровней отступов для отслеживания блоков
  end
  
  # Основной метод анализа с поддержкой отступов
  def analyze(source_code)
    @tokens = []
    lines = source_code.split("\n")
    
    lines.each_with_index do |line, idx|
      @line = idx + 1
      
      # Пропускаем пустые строки и комментарии
      stripped = line.lstrip
      if stripped.empty? || stripped.start_with?('#')
        next
      end
      
      # Вычисляем отступ (количество пробелов в начале строки)
      indent_level = line.length - stripped.length
      
      # Обработка изменения отступа
      _process_indent(indent_level)
      
      # Анализируем саму строку
      _analyze_line(stripped)
    end
    
    # В конце файла закрываем все открытые блоки
    while @indent_stack.length > 1
      @indent_stack.pop
      @tokens << { type: 'DEDENT', code: 0, value: 'DEDENT' }
    end
    
    @tokens
  end
  
  private
  
  # Обработка изменения уровня отступа
  def _process_indent(indent_level)
    current_indent = @indent_stack[-1]
    
    if indent_level > current_indent
      # Увеличение отступа - начало блока
      @indent_stack.push(indent_level)
      @tokens << { type: 'INDENT', code: 0, value: 'INDENT' }
    elsif indent_level < current_indent
      # Уменьшение отступа - конец блока(ов)
      while @indent_stack[-1] > indent_level
        @indent_stack.pop
        @tokens << { type: 'DEDENT', code: 0, value: 'DEDENT' }
      end
      
      if @indent_stack[-1] != indent_level
        raise "Лексическая ошибка (строка #{@line}): Неправильный отступ: #{indent_level}"
      end
    end
  end
  
  # Анализ одной строки (без отступа)
  def _analyze_line(line)
    @tokens_line = []
    @pos = 0
    @input = line
    @state = :start
    
    while @pos < @input.length
      char = @input[@pos]
      
      case @state
      when :start
        process_start_state(char)
      when :identifier
        process_identifier_state(char)
      when :number
        process_number_state(char)
      when :number_dot
        process_number_dot_state(char)
      when :number_exp
        process_number_exp_state(char)
      when :number_exp_sign
        process_number_exp_sign_state(char)
      when :string_single
        process_string_single_state(char)
      when :string_double
        process_string_double_state(char)
      when :operation
        process_operation_state(char)
      when :comment
        process_comment_state(char)
      else
        raise "Неизвестное состояние: #{@state}"
      end
      
      @pos += 1
      @column += 1
    end
    
    # Обработка последнего токена строки
    finalize_state
  end
  
  private
  
  # S - начальное состояние
  def process_start_state(char)
    @buffer = ''
    
    case char
    when /[a-zA-Z_]/
      @buffer += char
      @state = :identifier
    when /[0-9]/
      @buffer += char
      @state = :number
    when '.'
      @buffer += char
      @state = :number_dot
    when "'"
      @buffer = ''
      @state = :string_single
    when '"'
      @buffer = ''
      @state = :string_double
    when '#'
      @state = :comment
    when /[+\-*\/<>=:!]/
      @buffer += char
      @state = :operation
    when /[\(\)\[\],\n]/
      semantic_procedure_4(char)  # Разделитель
    when ' ', "\t", "\r"
      # Пробелы игнорируются
    else
      error("Неожиданный символ '#{char}'")
    end
  end
  
  # Обработка идентификатора или ключевого слова
  def process_identifier_state(char)
    if char =~ /[a-zA-Z0-9_]/
      @buffer += char
    else
      # Конец идентификатора
      semantic_procedure_2  # Проверка на служебное слово
      @pos -= 1  # Вернуть символ
      @column -= 1
      @state = :start
    end
  end
  
  # Обработка числа
  def process_number_state(char)
    case char
    when /[0-9]/
      @buffer += char
    when '.'
      @buffer += char
      @state = :number_dot
    when /[eE]/
      @buffer += char
      @state = :number_exp
    when /[a-zA-Z_]/
      # Число не может переходить в идентификатор
      error("Недопустимый символ в числе: '#{char}'")
    else
      # Конец числа
      semantic_procedure_3  # Числовая константа
      @pos -= 1
      @column -= 1
      @state = :start
    end
  end
  
  # Обработка числа после точки
  def process_number_dot_state(char)
    case char
    when /[0-9]/
      @buffer += char
      # Остаемся в этом состоянии
    when /[eE]/
      @buffer += char
      @state = :number_exp
    else
      # Конец числа
      if @buffer == '.'
        # Это разделитель, а не число
        semantic_procedure_4('.')
      else
        semantic_procedure_3
      end
      @pos -= 1
      @column -= 1
      @state = :start
    end
  end
  
  # Обработка экспоненциальной части
  def process_number_exp_state(char)
    case char
    when /[0-9]/
      @buffer += char
    when /[+\-]/
      @buffer += char
      @state = :number_exp_sign
    else
      error("Ожидается цифра или знак после 'e'")
    end
  end
  
  # Обработка знака экспоненты
  def process_number_exp_sign_state(char)
    if char =~ /[0-9]/
      @buffer += char
    else
      # Конец числа
      semantic_procedure_3
      @pos -= 1
      @column -= 1
      @state = :start
    end
  end
  
  # Обработка строки в одинарных кавычках
  def process_string_single_state(char)
    if char == "'"
      semantic_procedure_string  # Строковая константа
      @state = :start
    elsif char == "\n"
      error("Незакрытая строковая константа")
    else
      @buffer += char
    end
  end
  
  # Обработка строки в двойных кавычках
  def process_string_double_state(char)
    if char == '"'
      semantic_procedure_string
      @state = :start
    elsif char == "\n"
      error("Незакрытая строковая константа")
    else
      @buffer += char
    end
  end
  
  # Обработка операций
  def process_operation_state(char)
    # Попытка создать двухсимвольную операцию
    two_char = @buffer + char
    
    if @tables.find_operation(two_char)
      @buffer = two_char
      semantic_procedure_6  # Операция
      @state = :start
    elsif @tables.find_operation(@buffer)
      semantic_procedure_6
      @pos -= 1
      @column -= 1
      @state = :start
    else
      error("Неизвестная операция '#{@buffer}'")
    end
  end
  
  # Обработка комментария
  def process_comment_state(char)
    if char == "\n"
      # Конец комментария
      @state = :start
      # Переход на новую строку
      @line += 1
      @column = 0
    end
    # Символы комментария игнорируются
  end
  
  # Завершение обработки
  def finalize_state
    case @state
    when :identifier
      semantic_procedure_2
    when :number, :number_dot, :number_exp_sign
      semantic_procedure_3
    when :operation
      semantic_procedure_6
    when :string_single, :string_double
      error("Незакрытая строковая константа")
    end
  end
  
  # Семантические процедуры
  
  # SP1: Идентификатор
  def semantic_procedure_1
    code = @tables.add_identifier(@buffer)
    @tokens << { type: 'I', code: code, value: @buffer }
    @buffer = ''
  end
  
  # SP2: Проверка на служебное слово
  def semantic_procedure_2
    code = @tables.find_keyword(@buffer)
    if code
      @tokens << { type: 'W', code: code, value: @buffer }
    else
      semantic_procedure_1
    end
    @buffer = ''
  end
  
  # SP3: Числовая константа
  def semantic_procedure_3
    code = @tables.add_number(@buffer)
    @tokens << { type: 'N', code: code, value: @buffer }
    @buffer = ''
  end
  
  # SP4: Разделитель
  def semantic_procedure_4(delim)
    display_delim = delim == "\n" ? "\\n" : delim
    
    code = @tables.find_delimiter(delim)
    if code
        @tokens << { type: 'R', code: code, value: display_delim }
    else
        error("Неизвестный разделитель '#{display_delim}'")
    end
    @buffer = ''
    
    # Отслеживание переходов на новую строку
    if delim == "\n"
      @line += 1
      @column = 0
    end
  end
  
  # SP6: Операция
  def semantic_procedure_6
    code = @tables.find_operation(@buffer)
    if code
      @tokens << { type: 'O', code: code, value: @buffer }
    else
      error("Неизвестная операция '#{@buffer}'")
    end
    @buffer = ''
  end
  
  # Строковая константа
  def semantic_procedure_string
    code = @tables.add_string(@buffer)
    @tokens << { type: 'C', code: code, value: @buffer }
    @buffer = ''
  end
  
  # Обработка ошибок
  def error(message)
    raise "Лексическая ошибка (строка #{@line}, столбец #{@column}): #{message}"
  end
  
  public
  
  # Сохранение токенов в файл
  def save_tokens(filename)
    File.open(filename, 'w') do |f|
      f.puts "# Последовательность токенов"
      f.puts "# Формат: ТИП КОД"
      @tokens.each do |token|
        f.puts "#{token[:type]}#{token[:code]}"
      end
    end
  end
  
  # Вывод токенов в читаемом виде
  def print_tokens
    puts "\n=== ТОКЕНЫ ==="
    @tokens.each_with_index do |token, i|
      puts "#{i + 1}. #{token[:type]}#{token[:code]} (#{token[:value]})"
    end
  end

end