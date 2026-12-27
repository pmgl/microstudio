class @Keyboard
  constructor:()->
    document.addEventListener "keydown",(event)=>@keydown(event)
    document.addEventListener "keyup",(event)=>@keyup(event)
    @keyboard =
      press: {}
      release: {}

    @previous = {}
    @keyByCode = Object.create(null)

  convertCode:(code,key)->
    return key.toUpperCase() if not code or code == "Unidentified"

    res = ""
    low = false
    for i in [0..code.length-1]
      c = code.charAt(i)
      if c == c.toUpperCase() and low
        res += "_"
        low = false
      else
        low = true
      res += c.toUpperCase()
    res

  keydown:(event)->
    if not event.altKey and not event.ctrlKey and not event.metaKey and not /Escape|(F\d+)/.test event.key
      event.preventDefault()

    code = @convertCode(event.code,event.key)
    # Modifiers can change event.key on repeats and keyup.
    key = @keyByCode[code] ?= event.key.toUpperCase()

    @keyboard[code] = 1
    @keyboard[key] = 1

    @updateDirectional()

  keyup:(event)->
    code = @convertCode(event.code,event.key)
    key = @keyByCode[code] ? event.key.toUpperCase()
    delete @keyByCode[code]

    @keyboard[code] = 0
    @keyboard[key] = 0
    # Two physical keys can share a name, e.g. both Shift keys.
    for other, held of @keyByCode
      @keyboard[held] = 1 if held == key or held == code

    @updateDirectional()

  updateDirectional:()->
    @keyboard.UP = @keyboard.KEY_W or @keyboard.ARROW_UP
    @keyboard.DOWN = @keyboard.KEY_S or @keyboard.ARROW_DOWN
    @keyboard.LEFT = @keyboard.KEY_A or @keyboard.ARROW_LEFT
    @keyboard.RIGHT = @keyboard.KEY_D or @keyboard.ARROW_RIGHT

  update:()->
    for key of @keyboard.press
      @keyboard.press[key] = 0

    for key of @keyboard.release
      @keyboard.release[key] = 0

    for key of @previous
      if @previous[key] and not @keyboard[key]
        @keyboard.release[key] = 1

    for key of @keyboard
      continue if key == "press" or key == "release"
      if @keyboard[key] and not @previous[key]
        @keyboard.press[key] = 1

    for key of @previous
      @previous[key] = 0

    for key of @keyboard
      continue if key == "press" or key == "release"
      @previous[key] = @keyboard[key]

    return

  reset:()->
    @keyByCode = Object.create(null)
    for key of @keyboard
      continue if key in ["press","release"]
      @keyboard[key] = 0
    return
