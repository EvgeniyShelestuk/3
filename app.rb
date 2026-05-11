require "json"
require "thread"
require "time"
require "webrick"

class Tamagotchi
  attr_reader :name, :last_event

  MAX_VALUE = 100
  MIN_VALUE = 0

  def initialize(name = "Mochi")
    @name = name
    @hunger = 32
    @energy = 78
    @mood = 72
    @last_tick = Time.now
    @last_event = "Привіт! #{@name} вже чекає на тебе."
    @mutex = Mutex.new
  end

  def snapshot
    @mutex.synchronize do
      tick!
      build_snapshot
    end
  end

  def act(action)
    @mutex.synchronize do
      tick!

      case action
      when "feed"
        change(hunger: -28, energy: 4, mood: 6)
        @last_event = "#{@name} смачно поїв і задоволено кліпає очима."
      when "play"
        if @energy < 18
          change(hunger: 4, mood: -6)
          @last_event = "#{@name} занадто втомлений для гри."
        else
          change(hunger: 16, energy: -22, mood: 24)
          @last_event = "#{@name} весело грається. Настрій росте!"
        end
      when "sleep"
        change(hunger: 12, energy: 34, mood: 8)
        @last_event = "#{@name} подрімав і набрався сил."
      else
        @last_event = "Невідома дія. #{@name} здивовано дивиться на тебе."
      end

      build_snapshot
    end
  end

  private

  def build_snapshot
    {
      name: @name,
      hunger: @hunger,
      energy: @energy,
      mood: @mood,
      health: health,
      mood_label: mood_label,
      face: face,
      status: status,
      last_event: @last_event
    }
  end

  def tick!
    now = Time.now
    elapsed = (now - @last_tick).floor
    return if elapsed < 5

    steps = elapsed / 5
    change(hunger: steps * 3, energy: -steps * 2, mood: -steps * 2)
    @last_tick += steps * 5

    @last_event = passive_event if critical?
  end

  def change(hunger: 0, energy: 0, mood: 0)
    @hunger = clamp(@hunger + hunger)
    @energy = clamp(@energy + energy)
    @mood = clamp(@mood + mood)
  end

  def clamp(value)
    [[value, MIN_VALUE].max, MAX_VALUE].min
  end

  def health
    hunger_score = MAX_VALUE - @hunger
    ((hunger_score + @energy + @mood) / 3.0).round
  end

  def critical?
    @hunger > 78 || @energy < 22 || @mood < 24
  end

  def status
    return "Голодний" if @hunger > 78
    return "Сонний" if @energy < 22
    return "Сумує" if @mood < 24
    return "У чудовій формі" if health > 78

    "Все нормально"
  end

  def mood_label
    return "щасливий" if @mood >= 72 && @hunger < 60 && @energy > 35
    return "стомлений" if @energy < 35
    return "голодний" if @hunger > 65
    return "сумний" if @mood < 40

    "спокійний"
  end

  def face
    return "T_T" if @mood < 28
    return "-_-" if @energy < 28
    return "o_o" if @hunger > 72
    return "^_^" if health > 76

    "._."
  end

  def passive_event
    return "#{@name} просить їсти." if @hunger > 78
    return "#{@name} хоче спати." if @energy < 22

    "#{@name} нудьгує без уваги."
  end
end

class TamagotchiServlet < WEBrick::HTTPServlet::AbstractServlet
  def initialize(server, pet)
    super(server)
    @pet = pet
  end

  def do_GET(_request, response)
    respond_json(response, @pet.snapshot)
  end

  def do_POST(request, response)
    action = parse_action(request)
    respond_json(response, @pet.act(action))
  end

  private

  def parse_action(request)
    return request.query["action"] if request.query["action"]

    body = request.body.to_s
    return nil if body.empty?

    JSON.parse(body)["action"]
  rescue JSON::ParserError
    nil
  end

  def respond_json(response, payload)
    response.status = 200
    response["Content-Type"] = "application/json; charset=utf-8"
    response.body = JSON.generate(payload)
  end
end

port = Integer(ENV.fetch("PORT", "4567"))
pet = Tamagotchi.new(ENV.fetch("PET_NAME", "Мотя"))

server = WEBrick::HTTPServer.new(
  Port: port,
  DocumentRoot: File.expand_path("public", __dir__),
  AccessLog: [],
  Logger: WEBrick::Log.new($stdout, WEBrick::Log::WARN)
)

server.mount("/api/pet", TamagotchiServlet, pet)
trap("INT") { server.shutdown }

puts "Tamagotchi запущено: http://localhost:#{port}"
server.start
