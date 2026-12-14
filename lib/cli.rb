#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative 'gamemode'
require_relative 'fork'

class Cli
  def initialize(args)
    @args_clone = args.map(&:clone)
    # helps "gets"
    # https://stackoverflow.com/a/2166914
    ARGV.clear
  end

  def run
    if @args_clone.empty?
      # interactive controller generation by default
      parse_controller_args([])
      generate_controller
      exit 0
    end

    # TODO: i smh doubt rubocop is wrong here but cba to investigate
    #       because the code does what i want
    #
    # rubocop:disable Lint/UnreachableLoop
    until @args_clone.empty?
      arg = @args_clone.shift

      case arg
      when 'h', '-h', '--help', 'help', 'bruder was', '???', '?'
        show_help
        exit 0
      when 'g', 'generate'
        res = @args_clone.shift
        case res
        when 'c', 'controller', 'mode', 'gamemode'
          res_controller
          exit 0
        when 'f', 'fork'
          res_fork
          exit 0
        else
          puts "Unknown resource '#{res}'"
          puts 'Possible options: controller, fork'
          exit 1
        end
      else
        puts "Unknown argument '#{arg}' see --help"
        exit 1
      end
    end
    # rubocop:enable Lint/UnreachableLoop
  end

  def res_fork
    if @args_clone.empty?
      puts 'Missing fork name'
      exit 1
    end
    if @args_clone.length > 1
      puts 'Too many arguments'
      exit 1
    end
    name = @args_clone.first
    generate_fork(name)
  end

  def res_controller
    parse_controller_args(@args_clone)
    generate_controller
  end

  def generate_fork(name)
    puts "generating fork '#{name}'"
    fork = Fork.new(name)
    fork.create
  end

  def generate_controller
    parent = Controller.base_pvp
    if @args[:parent]
      parent = Item.find(Controller.parents, @args[:parent])
      options = Controller.parents.map(&:name).join(', ')
      raise "Parent controller '#{@args[:parent]}' not found. Options: #{options}" if parent.nil?

      parent = parent.value
    else
      puts 'Choose your parent controller'
      # passing parent as a string if we already have an object is hacky
      @args[:parent] = pick_item(Controller.parents).value.name.to_snake
    end

    mode = Gamemode.new(
      name: @args[:name],
      parent: parent
    )
    # puts mode.gen_cpp_header
    # puts mode.gen_cpp_source

    mode.write_cpp_header
    mode.write_cpp_source
    mode.write_cmake
  end

  def show_help
    puts 'usage: ./scripts/cli generate [resource] [options]'
    puts 'resources:'
    puts ' controller'
    puts ' fork'
    puts 'description:'
    puts '  generates the source and header file'
    puts '  for a new controller or creates an entire fork'
    puts 'controller parameters:'
    puts '  controller_name - the controller name cane be prefixed with a path'
    puts '                    common prefixes are ddrace/, ball/, instagib/, vanilla/'
    puts '                    they represent categories and are directories in the source code'
    puts '  parent_controller - controller to inherit from'
    puts 'fork parameters:'
    puts '  name - the name of the fork in lower_snake_case'
    puts 'examples:'
    puts '  ./scripts/cli g fork my_fork'
    puts '  ./scripts/cli g controller zombie_party:base_pvp'
    puts '  ./scripts/cli g controller mmo:vanilla_dm'
    puts '  ./scripts/cli g controller my_new_mode:insta_core'
    puts '  ./scripts/cli g controller ddrace/xxlddrace:insta_core'
  end

  # Interactive menu to pick an item
  #
  # @param items [Array<Item>] list of item instances to choose from
  # @return [Item] selected item
  def pick_item(items)
    # TODO: add fuzzy search and arrow key navigation

    loop do
      items.each_with_index do |item, idx|
        default_note = item.default? ? ' (default)' : ''
        puts "#{idx}. #{item.name}#{default_note} - #{item.description}"
      end

      choice = nil
      default_item = items.find(&:default?)
      if default_item
        print '> '
        val = $stdin.gets.chomp
        unless val.match?(/^\d+$/)
          puts "Defaulted to #{default_item.name}"
          return default_item
        end

        choice = val.to_i
      else
        choice = gets_number
      end

      item = items[choice]
      return item unless item.nil?

      puts 'Invalid index!'
    end
  end

  ## TODO: add unit tests once the args are finalized
  def parse_controller_args(args)
    @args = {}

    until args.empty?
      arg = args.shift

      case arg
      when 'h', '-h', '--help', 'help', 'bruder was', '???', '?'
        show_help
        exit 0
      when /^--/
        raise "Unknown option '#{arg}'"
      when /^-/
        raise "Unknown flag '#{arg}'"
      else
        raise "Unexpected argument '#{arg}'" unless @args[:name].nil?

        name = arg
        if name.include?(':')
          parts = name.split(':')
          @args[:name] = parts.shift
          @args[:parent] = parts.join(':')
        else
          @args[:name] = name
        end
      end
    end

    fetch_args_interactive if @args[:name].nil?
  end

  def gets_non_empty
    loop do
      print '> '
      val = $stdin.gets.chomp
      return val unless val.empty?

      puts 'Value can not be empty. Please try again.'
    end
  end

  def gets_number
    loop do
      print '> '
      val = $stdin.gets.chomp
      return val.to_i if val.match?(/^\d+$/)

      puts 'Please provide a valid number'
    end
  end

  def gets_snake_case
    loop do
      print '> '
      val = $stdin.gets.chomp
      return val if val.lower_snake_case?

      puts 'Value has to be lower_snake_caase. Please try again.'
    end
  end

  def fetch_args_interactive
    puts 'Choose your controller name (use lower_snake_case)'
    @args[:name] = gets_snake_case

    puts 'Choose your parent controller'
    # passing parent as a string if we already have an object is hacky
    @args[:parent] = pick_item(Controller.parents).key
  end
end

Cli.new(ARGV).run
