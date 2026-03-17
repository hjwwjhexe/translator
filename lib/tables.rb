# frozen_string_literal: true

# Класс для работы с таблицами лексем
class LexemeTables
  attr_reader :keywords, :operations, :delimiters
  attr_reader :identifiers, :numbers, :strings
  
  def initialize
    @keywords = load_table('data/keywords.txt')
    @operations = load_table('data/operations.txt')
    @delimiters = load_table('data/delimiters.txt')
    
    # Динамические таблицы (заполняются при анализе)
    @identifiers = {}   # { имя => код }
    @numbers = {}       # { значение => код }
    @strings = {}       # { значение => код }
    
    @id_counter = 0
    @num_counter = 0
    @str_counter = 0
  end
  
  # Загрузка статической таблицы из файла
    def load_table(filename)
    table = {}
    File.readlines(filename).each do |line|
        line = line.strip
        next if line.empty? || line.start_with?('#')
        
        # Разбиваем строку на части (символ и код)
        parts = line.split(' ', 2)
        next if parts.length < 2
        
        symbol = parts[0]
        code = parts[1].to_i
        
        # Обработка специальных символов
        if symbol == '\\n'
        table["\n"] = code
        else
        table[symbol] = code
        end
    end
    table
    rescue Errno::ENOENT
    puts "Предупреждение: файл #{filename} не найден"
    {}
    end

  # Поиск служебного слова
  def find_keyword(word)
    @keywords[word]
  end
  
  # Поиск операции
  def find_operation(op)
    @operations[op]
  end
  
  # Поиск разделителя
  def find_delimiter(delim)
    @delimiters[delim]
  end
  
  # Добавление идентификатора
  def add_identifier(name)
    return @identifiers[name] if @identifiers.key?(name)
    
    @id_counter += 1
    @identifiers[name] = @id_counter
    @id_counter
  end
  
  # Добавление числовой константы
  def add_number(value)
    return @numbers[value] if @numbers.key?(value)
    
    @num_counter += 1
    @numbers[value] = @num_counter
    @num_counter
  end
  
  # Добавление строковой константы
  def add_string(value)
    return @strings[value] if @strings.key?(value)
    
    @str_counter += 1
    @strings[value] = @str_counter
    @str_counter
  end
  
  # Сохранение таблиц в файлы
  def save_tables(output_dir)
    save_identifier_table("#{output_dir}/identifiers.txt")
    save_number_table("#{output_dir}/numbers.txt")
    save_string_table("#{output_dir}/strings.txt")
  end
  
  private
  
  def save_identifier_table(filename)
    File.open(filename, 'w') do |f|
      f.puts "# Таблица идентификаторов"
      f.puts "# Код\tИмя"
      @identifiers.sort_by { |_, code| code }.each do |name, code|
        f.puts "#{code}\t#{name}"
      end
    end
  end
  
  def save_number_table(filename)
    File.open(filename, 'w') do |f|
      f.puts "# Таблица числовых констант"
      f.puts "# Код\tЗначение"
      @numbers.sort_by { |_, code| code }.each do |value, code|
        f.puts "#{code}\t#{value}"
      end
    end
  end
  
  def save_string_table(filename)
    File.open(filename, 'w') do |f|
      f.puts "# Таблица строковых констант"
      f.puts "# Код\tЗначение"
      @strings.sort_by { |_, code| code }.each do |value, code|
        f.puts "#{code}\t#{value}"
      end
    end
  end
end