# Runs bin/rexp against a fake `rex` that logs each call: ruby test/rexp_test.rb
require 'json'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'

FAKE_REX = <<~'RUBY'
  #!/usr/bin/env ruby
  require 'json'
  File.open(ENV['REX_LOG'], 'a') { |log| log.puts JSON.dump(ARGV[0] == 'api' ? [ARGV[2], JSON.parse($stdin.read)] : ARGV) }
  puts JSON.dump(
    'sessions' => [{ 'label' => 'running', 'session_id' => 'session:old' }],
    'session_id' => 'session:new',
    'initial_windows' => [0, 1].map { |w| { 'window_id' => "w#{w}", 'block_ids' => ["w#{w}b0", "w#{w}b1"] } }
  )
RUBY

class RexpTest < Minitest::Test
  def setup
    @dir = File.realpath(Dir.mktmpdir)
    Dir.mkdir("#{@dir}/sub")
    File.write("#{@dir}/rex", FAKE_REX)
    File.chmod(0o755, "#{@dir}/rex")
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def rexp(*args, yaml: nil, env: {})
    File.write("#{@dir}/demo.yml", yaml) if yaml
    env = { 'TMUXP_CONFIGDIR' => @dir, 'REX_LOG' => "#{@dir}/log", 'PATH' => "#{@dir}:#{ENV['PATH']}" }.merge(env)
    Open3.capture3(env, File.expand_path('../bin/rexp', __dir__), *args)
  end

  def calls
    File.readlines("#{@dir}/log").map { |line| JSON.parse(line) }
  end

  def panes(yaml)
    out, err, status = rexp('-n', 'demo', yaml: "session_name: demo\nwindows:\n- window_name: one\n  panes:\n#{yaml.gsub(/^/, "  ")}")
    assert status.success?, err
    blocks = lambda do |node|
      node['block'] ? [node['block']['options']] : blocks.(node['split']['before']) + blocks.(node['split']['after'])
    end
    blocks.(JSON.parse(out)['initial_windows'][0]['layout'])
  end

  def test_pane_commands
    inputs = panes(<<~YAML).map { |pane| pane['initial_input'] }
      - ls
      - [cd /, ls]
      - blank
      - pane
      - null
      - focus: true
      - shell_command: [{cmd: vim, enter: false}]
        shell_command_before: nvm use
    YAML
    assert_equal ["ls\n", "cd /\nls\n", '', '', '', '', "nvm use\nvim"], inputs
  end

  def test_pane_start_directory
    assert_equal ["#{@dir}/sub"], panes("- start_directory: #{@dir}/sub\n").map { |pane| pane['cwd'] }
  end

  def test_start_directory_is_relative_to_the_file
    out, = rexp('-n', 'demo', yaml: "session_name: demo\nstart_directory: ./sub\nwindows:\n- panes: [ls]\n")
    assert_includes out, "#{@dir}/sub"
  end

  def test_focus
    out, err, = rexp('-d', 'demo', yaml: <<~YAML)
      session_name: demo
      windows:
      - panes: [a, {focus: true}]
      - focus: true
        panes: [a, b]
    YAML
    assert_equal 'session:new', out.strip, err
    assert_equal %w[session.list session.create session.focus_block session.focus_window], calls.map(&:first)
    assert_equal 'w0b1', calls[2][1]['block_id']
    assert_equal 'w1', calls[3][1]['window_id']
  end

  def test_running_session_is_reused
    out, = rexp('-d', 'demo', yaml: "session_name: running\nwindows:\n- panes: [ls]\n")
    assert_equal 'session:old', out.strip
    assert_equal ['session.list'], calls.map(&:first)
  end

  # The plugin reads this message to know what to ask for
  def test_unset_variable
    yaml = "session_name: app-${YOUR_COMPANY_APP}\nwindows:\n- panes: [ls]\n"
    _, err, status = rexp('-n', 'demo', yaml: yaml, env: { 'YOUR_COMPANY_APP' => nil })
    refute status.success?
    assert_equal 'YOUR_COMPANY_APP is not set', err.strip
    out, = rexp('-n', 'demo', env: { 'YOUR_COMPANY_APP' => 'web' })
    assert_equal 'app-web', JSON.parse(out)['label']
  end

  def test_json
    json = JSON.pretty_generate('session_name' => 'j', 'windows' => [{ 'panes' => ['vim'] }]).gsub('  ', "\t")
    File.write("#{@dir}/config.json", json)
    out, err, = rexp('-n', 'config')
    assert_includes out, '"initial_input": "vim\n"', err
  end

  def test_paths
    session = ->(name) { "session_name: #{name}\nstart_directory: ./\nbefore_script: ./hook\nwindows:\n- panes: [ls]\n" }
    File.write("#{@dir}/sub/.tmuxp.yaml", session.('project'))
    File.write("#{@dir}/sub/dev.json", JSON.dump('session_name' => 'dev', 'windows' => [{ 'panes' => ['ls'] }]))
    File.write("#{@dir}/sub/hook", "#!/bin/sh\ntouch '#{@dir}/hooked'\n")
    File.chmod(0o755, "#{@dir}/sub/hook")
    no_config = { 'TMUXP_CONFIGDIR' => nil, 'XDG_CONFIG_HOME' => "#{@dir}/none", 'HOME' => @dir }
    Dir.chdir("#{@dir}/sub") do
      { '.' => 'project', './' => 'project', '../sub' => 'project', "#{@dir}/sub" => 'project', '~/sub' => 'project',
        './dev.json' => 'dev', 'dev.json' => 'dev' }.each do |path, label|
        out, err, status = rexp('-n', path, env: no_config)
        assert status.success?, "#{path}: #{err}"
        request = JSON.parse(out)
        assert_equal label, request['label'], path
        assert_equal "#{@dir}/sub", request['initial_windows'][0]['layout']['block']['options']['cwd'], path
      end
    end
    _, err, status = rexp('-d', "#{@dir}/sub")
    assert status.success?, err
    assert File.exist?("#{@dir}/hooked")
  end

  def test_names_come_from_the_tmuxp_directory
    windows = "windows:\n- panes: [ls]\n"
    File.write("#{@dir}/sub.yml", "session_name: named\n#{windows}")
    File.write("#{@dir}/my.app.yml", "session_name: dotted\n#{windows}")
    File.write("#{@dir}/sub/.tmuxp.yaml", "session_name: project\n#{windows}")
    Dir.chdir(@dir) do
      assert_equal 'named', JSON.parse(rexp('-n', 'sub')[0])['label']
      assert_equal 'dotted', JSON.parse(rexp('-n', 'my.app')[0])['label']
      File.delete("#{@dir}/sub.yml")
      assert_equal "no such session file: sub\n", rexp('-n', 'sub')[1]
    end
  end

  def test_lists_every_format
    %w[b.yaml a.yml c.json notes.txt].each { |name| File.write("#{@dir}/#{name}", '') }
    assert_equal %w[a b c], rexp[0].split
  end
end
