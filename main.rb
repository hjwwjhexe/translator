#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative 'lib/lexer'
require_relative 'lib/opn_converter'

# Проверка аргументов
if ARGV.empty?
  puts "Использование: ruby main.rb <файл.py> [--opn]"
  puts "Опции:"
  puts "  --opn    Преобразовать в обратную польскую запись"
  puts ""
  puts "Примеры:"
  puts "  ruby main.rb examples/example1.py           # Только лексический анализ"
  puts "  ruby main.rb examples/example1.py --opn     # Лексический анализ + ОПЗ"
  exit 1
end

input_file = ARGV[0]
convert_to_opn = ARGV.include?('--opn')

unless File.exist?(input_file)
  puts "Ошибка: файл '#{input_file}' не найден"
  exit 1
end

# Чтение исходного файла
source_code = File.read(input_file)

puts "=" * 70
if convert_to_opn
  puts "ТРАНСЛЯТОР Python → Java (с ОПЗ)"
else
  puts "ЛЕКСИЧЕСКИЙ АНАЛИЗАТОР Python → Java"
end
puts "=" * 70
puts "\nВходной файл: #{input_file}"
puts "Размер: #{source_code.length} символов\n"

# Создание лексического анализатора
lexer = Lexer.new

begin
  # Этап 1: Лексический анализ
  puts "\n--- Этап 1: Лексический анализ ---"
  lexer.analyze(source_code)
  
  puts "✓ Анализ завершен успешно!"
  puts "  Найдено токенов: #{lexer.tokens.length}"
  
  # Вывод статистики
  puts "\nСтатистика:"
  puts "  Идентификаторов: #{lexer.tables.identifiers.length}"
  puts "  Чисел: #{lexer.tables.numbers.length}"
  puts "  Строк: #{lexer.tables.strings.length}"
  
  # Вывод токенов
  lexer.print_tokens
  
  # Сохранение результатов лексического анализа
  output_dir = 'output'
  lexer.save_tokens("#{output_dir}/tokens.txt")
  lexer.tables.save_tables(output_dir)
  
  puts "\n--- Результаты лексического анализа ---"
  puts "  Токены: #{output_dir}/tokens.txt"
  puts "  Идентификаторы: #{output_dir}/identifiers.txt"
  puts "  Числа: #{output_dir}/numbers.txt"
  puts "  Строки: #{output_dir}/strings.txt"
  
  # Этап 2: Преобразование в ОПЗ (если запрошено)
  if convert_to_opn
    puts "\n--- Этап 2: Преобразование в ОПЗ ---"
    
    converter = OPNConverter.new(lexer.tokens, lexer.tables)
    opn = converter.convert
    
    puts "✓ Преобразование завершено!"
    puts "  Элементов в ОПЗ: #{opn.length}"
    
    # Вывод ОПЗ
    converter.print_opn
    
    # Сохранение ОПЗ
    converter.save_opn("#{output_dir}/opn.txt")
    
    puts "\n--- Результаты преобразования в ОПЗ ---"
    puts "  ОПЗ: #{output_dir}/opn.txt"
  end
  
  puts "\n✓ Готово!"
  
rescue => e
  puts "\n✗ ОШИБКА: #{e.message}"
  puts e.backtrace.first(5).join("\n") if ENV['DEBUG']
  exit 1
end