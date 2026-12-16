class AppUI
  constructor:(@app)->
    @sections = [
      "code"
      "sprites"
      "maps"
      "assets"
      "sounds"
      "music"
      "doc"
      "sync"
      "options"
      "publish"
      "tabs"
    ]

    @menuoptions = [
      "home"
      "explore"
      "projects"
      "help"
      "tutorials"
      "about"
      "usersettings"
    ]

    for s in @sections
      do (s)=>
        if document.getElementById("menuitem-#{s}")?
          document.getElementById("menuitem-#{s}").addEventListener "click",(event)=>
            @setSection(s,true)

    @warning_messages = []

    document.addEventListener "keydown",(e)=>
      if (if window.navigator.platform.match("Mac") then e.metaKey else e.ctrlKey) && e.keyCode == 83
        e.preventDefault()
        switch @current_section
          when "code" then @app.editor.checkSave true
          when "sprites" then @app.sprite_editor.checkSave true
          when "maps" then @app.map_editor.checkSave true
          when "doc" then @app.doc_editor.checkSave true
          when "assets" then @app.assets_manager.text_viewer.checkSave true

    for s in @menuoptions
      do (s)=>
        e = document.getElementById("menu-#{s}")
        if e?
          e.addEventListener "click",(event)=>
            if window.ms_standalone and s == "explore"
              window.open "https://microstudio.dev/explore/","_blank"
            else if window.ms_standalone and s == "home"
              window.open "https://microstudio.dev","_blank"
            else
              @setMainSection(s,true)

    @setAction "logo",()=>
      if window.ms_standalone
        window.open "https://microstudio.dev","_blank"
      else
        @setMainSection("home",true)

    if window.ms_standalone
      document.getElementById("menu-community").parentNode.href = "https://microstudio.dev/community/"

      document.getElementById("projectoptions-users-content").style.display = "none"
      document.getElementById("publish-box-online").style.display = "none"
      document.getElementById("usersetting-block-nickname").style.display = "none"
      document.getElementById("usersetting-block-email").style.display = "none"
      document.getElementById("usersetting-block-newsletter").style.display = "none"
      document.getElementById("usersetting-block-account-type").style.display = "none"

      document.body.classList.add "standalone"

    #@setSection("options")
    @createLoginFunctions()



    advanced = document.getElementById("advanced-create-project-options-button")
    @setAction "create-project-button",()=>
      @show "create-project-overlay"
      @focus "create-project-title"
      document.getElementById("createprojectoption-type").value = "app"
      document.getElementById("createprojectoption-language").value = window.ms_default_project_language or "microscript_v2"
      document.getElementById("createprojectoption-graphics").value = "M1"
      document.getElementById("createprojectoption-networking").checked = false
      document.getElementById("create-project-option-lib-matterjs").checked = false
      document.getElementById("create-project-option-lib-cannonjs").checked = false
      @hideAdvanced()

    @hideAdvanced = ()=>
      advanced.classList.remove "open"
      document.getElementById("advanced-create-project-options").style.display = "none"
      advanced.childNodes[1].innerText = @app.translator.get "Advanced"

    advanced.addEventListener "click",()=>
      if advanced.classList.contains "open"
        @hideAdvanced()
      else
        advanced.classList.add "open"
        document.getElementById("advanced-create-project-options").style.display = "block"
        advanced.childNodes[1].innerText = @app.translator.get "Hide advanced options"

    @setAction "import-project-button",()=>
      input = document.createElement "input"
      input.type = "file"
      input.accept = "application/zip"
      input.addEventListener "change",(event)=>
        files = event.target.files
        if files.length>=1
          f = files[0]
          @app.importProject f

      input.click()

    @setAction "home-action-explore",()=>
      @setMainSection("explore")

    @setAction "home-action-create",()=>
      @setMainSection("projects")

    document.getElementById("create-project-overlay").addEventListener "mousedown",(event)=>
      if event.target != document.getElementById("create-project-overlay")
        return true

      b = document.getElementById("create-project-window").getBoundingClientRect()
      if event.clientX < b.x or event.clientX > b.x+b.width or event.clientY < b.y or event.clientY > b.y+b.height
        @hide "create-project-overlay"
      true

    @setAction "create-project-submit",()=>
      title = @get("create-project-title").value
      slug = RegexLib.slugify(title)
      if title.length > 0 and slug.length > 0
        libs = []
        if document.getElementById("create-project-option-lib-matterjs").checked
          libs.push "matterjs"
        if document.getElementById("create-project-option-lib-cannonjs").checked
          libs.push "cannonjs"

        @app.createProject title,slug,
          type: document.getElementById("createprojectoption-type").value
          language: document.getElementById("createprojectoption-language").value
          graphics: document.getElementById("createprojectoption-graphics").value
          networking: document.getElementById("createprojectoption-networking").checked
          libs: libs

        @hide "create-project-overlay"
        @get("create-project-title").value = ""

    @doc_splitbar = new SplitBar("doc-section","horizontal")
    @doc_splitbar.auto = 1
    @code_splitbar = new SplitBar("code-section","horizontal")
    @code_splitbar.auto = 1
    @runtime_splitbar = new SplitBar("runtime-container","vertical")
    @runtime_splitbar.auto = 1.5
    @runtime_splitbar.initPosition(67)
    @server_splitbar = new SplitBar "runtime-terminal","horizontal"
    @server_splitbar.initPosition(50)
    @server_splitbar.closed1 = true
    
    @debug_splitbar = new SplitBar("terminal-debug-container","horizontal")
    @debug_splitbar.closed2 = true
    @debug_splitbar.splitbar_size = 12

    @setAction "backtoprojects",()=>
      if @app.project?
        @app.project.savePendingChanges ()=>
          @backToProjectList(true)
      else
        @backToProjectList(true)

    @get("create_nick").addEventListener "input",()=>
      value = @get("create_nick").value
      if value != RegexLib.fixNick(value)
        @get("create_nick").value = RegexLib.fixNick(value)

    @startSaveStatus()

    @last_activity = Date.now()

    document.addEventListener "mousemove",()=>
      @last_activity = Date.now()

    document.addEventListener "keydown",()=>
      @last_activity = Date.now()

    document.querySelector("#projects-search input").addEventListener "input",()=>
      search = document.querySelector("#projects-search input").value.toLowerCase()
      list = document.getElementById("project-list").childNodes
      if search.trim().length>0
        for p in list
          continue if not p.dataset.title?
          ok = p.dataset.title.toLowerCase().indexOf(search)>=0
          ok |= p.dataset.description.toLowerCase().indexOf(search)>=0
          ok |= p.dataset.tags.toLowerCase().indexOf(search)>=0
          ok |= p.dataset.public and "public".indexOf(search)>=0
          if ok
            p.style.display = "inline-block"
          else
            p.style.display = "none"
      else
        for p in list
          p.style.display = "inline-block"

    document.querySelector("#home-section").addEventListener "scroll",()=>
      scroll = Math.min(60,document.querySelector("#home-section").scrollTop)
      document.querySelector("#home-header-background").style.height = "#{scroll}px"
      #document.querySelector("#home-section .part1").style["padding-top"] = "#{160-scroll}px"


    document.getElementById("myprojects").addEventListener "dragover",(event)=>
      event.preventDefault()

    document.getElementById("myprojects").addEventListener "drop",(event)=>
      event.preventDefault()
      if event.dataTransfer.items and event.dataTransfer.items[0]?
        @app.importProject(event.dataTransfer.items[0].getAsFile())

    @createFullscreenFeatures()
    @createProjectSideBarCollapse()   

    setInterval (()=>@checkActivity()),10000

    @reboot_date = 1689163200000
    @checkRebootMessage()

  checkRebootMessage:()->
    if @reboot_date and Date.now()<@reboot_date+1000*60*2
      document.querySelector(".main-container").style.top = "100px"
      div = document.createElement "div"
      div.classList.add "meta-message"
      funk = ()=>
        minutes = Math.max(0,@reboot_date-Date.now())/60000
        if minutes>=120
          hours = Math.floor(minutes/60)
          div.innerHTML = "<i class='fas fa-info-circle'></i> "+@app.translator.get("microStudio will be down for server migration on %DATE% at %TIME%. Downtime will last a few minutes.").replace("%DATE%",new Date(@reboot_date).toLocaleDateString()).replace("%TIME%",new Date(@reboot_date).toLocaleTimeString())
        else if minutes>=2
          minutes = Math.floor(minutes)
          div.innerHTML = "<i class='fas fa-exclamation-circle'></i> "+@app.translator.get("Downtime will start in %MINUTES% minutes").replace("%MINUTES%",minutes)
        else
          div.innerHTML = "<i class='fas fa-exclamation-circle'></i> "+@app.translator.get("Downtime will start immediately")

      funk()
      setInterval (()=>funk()),30000
      document.body.appendChild div

  addWarningMessage:(text,icon="fa-exclamation-circle",id,dismissable)->
    if dismissable and id
      if localStorage.getItem(id)
        return

    div = document.createElement "div"
    div.classList.add "meta-message"

    span = document.createElement "span"
    span.innerHTML = "<i class='fas #{icon}'></i> #{text}"

    if dismissable
      close = document.createElement "i"
      close.classList.add "fa"
      close.classList.add "fa-times"

      close.addEventListener "click",()=>
        @removeWarningMessage div
        if id
          localStorage.setItem(id,true)

      div.appendChild close

    div.appendChild span

    @warning_messages.push div
    document.querySelector(".main-container").style.top = "#{60+40*@warning_messages.length}px"
    document.body.appendChild div
    @layoutWarningMessages()

  layoutWarningMessages:()->
    for w,i in @warning_messages
      w.style.top = "#{60+i*40}px"

  removeWarningMessage:(div)->
    if document.body.contains div
      document.body.removeChild div
      index = @warning_messages.indexOf div
      if index>=0
        @warning_messages.splice index,1
        document.querySelector(".main-container").style.top = "#{60+40*@warning_messages.length}px"
        @layoutWarningMessages()

  checkActivity:()->
    t = Date.now()-@last_activity
    if @app.project?
      if t>60*60*1000
        @backToProjectList(true)
      else
        @app.client.sendRequest
          name: "ping"

  backToProjectList:(useraction)->
    @hide "projectview"
    @show "myprojects"
    @app.runwindow.projectClosed()
    @app.debug.projectClosed()
    @app.tab_manager.projectClosed()
    @app.lib_manager.projectClosed()
    @app.project = null
    @project = null
    @app.updateProjectList()
    if useraction
      @app.app_state.pushState "projects","/projects/"
    if document.fullscreenElement
      document.exitFullscreen()


  setSection:(section,useraction)->
    if @makeProjectSideBarVisible? then @makeProjectSideBarVisible()
    @current_section = section

    for s in @sections
      do (s)=>
        element = document.getElementById("#{s}-section")
        menuitem = document.getElementById("menuitem-#{s}")
        return if not element? or not menuitem?
        if s == section
          element.style.display = "block"
          menuitem.classList.add "selected"
          if s == "tabs"
            @app.tab_manager.tabOpened()
        else
          element.style.display = "none"
          menuitem.classList.remove "selected"

        return

    menuitem = document.getElementById("menuitem-#{section}")
    if menuitem?
      menuitem.classList.add "selected"

    list = document.querySelectorAll ".menuitem-plugin"
    for item in list
      if item.id != "menuitem-#{section}"
        item.classList.remove "selected"

    @app.tab_manager.setTabView section

    if section == "sprites"
      @app.sprite_editor.spriteview.windowResized()

    if section == "code"
      @code_splitbar.update()
      @server_splitbar.update()
      @debug_splitbar.update()
      @runtime_splitbar.update()
      @app.runwindow.windowResized()
      @app.editor.editor.resize()
      @app.editor.update()

    if section == "sprites"
      @app.sprite_editor.update()

    if section == "maps"
      @app.map_editor.update()

    if section == "doc"
      @doc_splitbar.update()
      @app.doc_editor.editor.resize()
      @app.doc_editor.checkTutorial()

    if section == "sounds"
      @app.sound_editor.update()

    if section == "music"
      @app.music_editor.update()

    if section == "assets"
      @app.assets_manager.update()

    if section == "sync"
      @app.sync.update()

    if section == "options"
      @app.options.update()

    app.editor.editor.setReadOnly section != "code"
    app.doc_editor.editor.setReadOnly section != "doc"

    if useraction and @app.project?
      @app.app_state.pushState "project.#{@app.project.slug}.#{section}","/projects/#{@app.project.slug}/#{section}/"

    @app.runwindow.hideAll()

  accountRequired:(callback)->
    @logged_callback = callback

    @setDisplay "login-overlay","block"
    @hide "login-panel"
    @hide "create-account-panel"
    @hide "forgot-password-panel"
    @show "guest-panel"

  setMainSection:(section,useraction=false)->
    if section == "projects" and not @app.user?
      @accountRequired()
      return

    if useraction
      if section == "home"
        @app.app_state.pushState "home",if @app.translator.lang == "fr" then "/fr" else "/"
      else if section == "projects" and @project? and @current_section?
        @app.app_state.pushState "project.#{@project.slug}.#{@current_section}","/projects/#{@project.slug}/#{@current_section}/"
      else if section == "explore" and @app.explore.project
        p = @app.explore.project
        @app.app_state.pushState "project_details","/i/#{p.owner}/#{p.slug}/",{project: p}
      else
        name = {"help":"documentation"}[section] || section
        if name == "documentation"
          @app.documentation.pushState()
        else if name == "tutorials"
          @app.tutorials.tutorials_page.pushState()
        else
          @app.app_state.pushState name,"/#{name}/"

    for s in @menuoptions
      do (s)=>
        element = document.getElementById("#{s}-section")
        menuitem = document.getElementById("menu-#{s}")
        if s == section
          element.style.display = "block"
          menuitem.classList.add "selected" if menuitem?
        else
          element.style.display = "none"
          menuitem.classList.remove "selected" if menuitem?

    if section == "projects" and not @app.project?
      @hide "projectview"
      @show "myprojects"

    if section == "projects"
      @code_splitbar.update()
      @server_splitbar.update()
      @debug_splitbar.update()
      @runtime_splitbar.update()
      @app.runwindow.windowResized()

    if section == "explore"
      @app.explore.update()
    else
      @app.explore.closed()

    if section == "help"
      @app.documentation.updateViewPos()

    if section == "about"
      @app.about.setSection("about")

    if section == "tutorials"
      @app.tutorials.load()

    #@app.explore.closeDetails() if section != "explore"
    @app.runwindow.hideAll()
    return

  setDisplay:(element,value)->
    document.getElementById(element).style.display = value

  focus:(element)->
    document.getElementById(element).focus()

  get:(id)->
    document.getElementById(id)

  setAction:(id,callback)->
    @get(id).addEventListener "click",(event)=>
      event.preventDefault()
      callback(event)

  show:(element)->
    @setDisplay element,"block"

  hide:(element)->
    @setDisplay element,"none"

  createLoginFunctions:()->
    s1 = document.getElementById("switch_to_create_account")
    s2 = document.getElementById("switch_to_log_in")
    s3 = document.getElementById("switch_from_forgot_to_login")
    s4 = document.getElementById("forgot-password-link")
    s1.addEventListener "click",()=>
      @setDisplay "create-account-panel","block"
      document.getElementById("login-panel").style.display = "none"
    s2.addEventListener "click",()=>
      document.getElementById("create-account-panel").style.display = "none"
      document.getElementById("login-panel").style.display = "block"
    s3.addEventListener "click",()=>
      document.getElementById("forgot-password-panel").style.display = "none"
      document.getElementById("login-panel").style.display = "block"
    s4.addEventListener "click",()=>
      document.getElementById("forgot-password-panel").style.display = "block"
      document.getElementById("login-panel").style.display = "none"

    document.getElementById("login-window").addEventListener "click",(event)=>
      event.stopPropagation()

    document.getElementById("login-overlay").addEventListener "mousedown",(event)=>
      document.getElementById("login-overlay").style.display = "none"

    document.getElementById("login-window").addEventListener "mousedown",(event)=>
      event.stopPropagation()

    @setAction "login-button",()=>
      @showLoginPanel()

    @setAction "guest-action-login",()=>
      @showLoginPanel()

    @setAction "guest-action-create",()=>
      @showCreateAccountPanel()

    @setAction "create-account-button",()=>
      @showCreateAccountPanel()

    @setAction "create-account-toggle-terms",()=>
      @toggleTerms()

    @setAction "guest-action-guest",()=>
      @app.createGuest()
      document.getElementById("login-overlay").style.display = "none"

    document.querySelector(".username").addEventListener "mouseup",(event)=>
      event.stopPropagation()

    document.querySelector(".username").addEventListener "click",(event)=>
      e = document.querySelector(".usermenu")
      if window.ms_standalone
        e.classList.add "standalone"
        e.classList.remove "regular"
      else if @app.user.flags.guest or not @app.user.email?
        e.classList.add "guest"
        e.classList.remove "regular"
      else
        e.classList.add "regular"
        e.classList.remove "guest"

      if e.style.height == "0px"
        num = 0
        for c in e.childNodes
          if c.offsetParent?
            num += 1
        e.style.height = "#{42*num}px"
        if ! @usermenuclose
          @usermenuclose = document.body.addEventListener "mouseup",(event)=>
            e.style.height = "0px"
      else
        e.style.height = "0px"

    document.querySelector(".usermenu .logout").addEventListener "click",(event)=>
      @app.disconnect()

    document.querySelector(".usermenu .settings").addEventListener "click",(event)=>
      @app.openUserSettings()

    document.querySelector(".usermenu .profile").addEventListener "click",(event)=>
      @app.openUserProfile()

    document.querySelector(".usermenu .progress").addEventListener "click",(event)=>
      @app.openUserProgress()

    document.querySelector("#header-progress-summary").addEventListener "click",(event)=>
      @app.openUserProgress()

    document.querySelector(".usermenu .create-account").addEventListener "click",(event)=>
      @showCreateAccountPanel()

    document.querySelector(".usermenu .discard-account").addEventListener "click",(event)=>
      @app.disconnect()

    document.querySelector("#language-setting").addEventListener "mouseup",(event)=>
      event.stopPropagation()

    @createMainMenuFunction()

    document.querySelector("#language-setting").addEventListener "click",(event)=>
      e = document.querySelector("#language-menu")
      if not e.classList.contains "language-menu-open"
        e.classList.add "language-menu-open"
        if ! @languagemenuclose
          @languagemenuclose = document.body.addEventListener "mouseup",(event)=>
            e.classList.remove "language-menu-open"
      else
        e.classList.remove "language-menu-open"

    for lang in window.ms_languages
      do (lang)=>
        if document.querySelector("#language-choice-#{lang}")?
          document.querySelector("#language-choice-#{lang}").addEventListener "click",(event)=>@setLanguage(lang)

        if document.querySelector("#switch-to-#{lang}")?
          document.querySelector("#switch-to-#{lang}").addEventListener "click",(event)=>
            event.preventDefault()
            @setLanguage(lang)

    @setAction "login-submit",()=>
      @app.login @get("login_nick").value,@get("login_password").value

    @setAction "create-account-submit",()=>
      if not @get("create-account-tos").checked
        return alert(@app.translator.get("You must accept the terms of use in order to create an account."))
      @app.createAccount @get("create_nick").value,@get("create_email").value,@get("create_password").value,@get("create-account-newsletter").checked

    @setAction "forgot-submit",()=>
      @app.sendPasswordRecovery(document.getElementById("forgot_email").value)

  showLoginPanel:()->
    @setDisplay "login-overlay","block"
    @show "login-panel"
    @hide "create-account-panel"
    @hide "forgot-password-panel"
    @hide "guest-panel"

  showCreateAccountPanel:()->
    @setDisplay "login-overlay","block"
    @hide "login-panel"
    @show "create-account-panel"
    @hide "forgot-password-panel"
    @hide "guest-panel"

  userConnected:(nick)->
    return if @nick == nick
    @hide "login-button"
    @hide "create-account-button"
    @nick = nick
    if @app.user.flags.guest or not @app.user.email?
      @get("user-nick").innerHTML = @app.translator.get("Guest")
      document.querySelector(".username i").classList.remove("fa-user")
      document.querySelector(".username i").classList.add("fa-user-clock")
      document.querySelector(".username").classList.add("guest")
    else
      document.querySelector(".username i").classList.add("fa-user")
      document.querySelector(".username i").classList.remove("fa-user-clock")
      document.querySelector(".username").classList.remove("guest")
      @get("user-nick").innerHTML = nick
      if @project?
        @updateProjectTitle()
        @get("project-icon").src = location.origin+"/#{@project.owner.nick}/#{@project.slug}/#{@project.code}/icon.png"

      if not @app.user.flags.validated
        @addWarningMessage( @app.translator.get("Remember to validate your e-mail address"), "fa-exclamation-circle", "validate_email_"+Math.floor( Date.now()/1000/3600/24/2 ), true )

    @get("user-nick").style.display = "inline-block"
    #@show "user-info"
    @show("login-info")
    @hide "login-overlay"

    @setMainSection "projects",location.pathname.length<4 # home page with language variation => record jump to /projects/

    # @addWarningMessage """Join <a target="_blank" href="https://itch.io/jam/microstudio-mini-jam-2">microStudio mini-jam #2</a>! From October 24/25. More info in the <a target="_blank" href="https://microstudio.dev/community/news/mini-jam-2/235/">Community Forum</a> and <a target="_blank" href="https://discord.gg/BDMqjxd">Discord</a>""","fa-info-circle","mini_jam_2_#{Math.floor(Date.now()/1000/3600/12)}",true

    if @app.user.info.size>@app.user.info.max_storage
      text = @app.translator.get "Your account is out of space!"
      text += " "+@app.translator.get("You are using %USED% of the %ALLOWED% you are allowed." ).replace("%USED%",@displayByteSize(@app.user.info.size)).replace("%ALLOWED%",@displayByteSize(@app.user.info.max_storage))
      text += " <a href='https://microstudio.dev/community/tips/your-account-is-out-of-space/109/' target='_blank'>#{@app.translator.get("More info...")}</a>"
      @addWarningMessage text,undefined,"out_of_storage",false
    #if not @project?
    #  @show "myprojects"
    #  @hide "projectview"
      #@get("menu-projects").style.display = "inline-block"
    #@setMainSection "projects"

  userDisconnected:()->
    @get("login-button").style.display = "block"
    @get("user-nick").innerHTML = "nick"
    #@hide "menu-projects"
    @hide "login-info"
    @nick = null
    @project = null
    #@get("user-info").style.display = "none"

  showLoginButton:()->
    @get("login-button").style.display = "block"
    @get("create-account-button").style.display = "block"

  popMenu:()->
    document.querySelector("header").style.transform = "translateY(0%)"

  createProjectBox:(p)->
    element = document.createElement "a"
    element.classList.add "project-box"
    element.id = "project-box-#{p.slug}"
    element.href = "/projects/#{p.slug}/code/"

    element.dataset.title = p.title
    element.dataset.description = p.description
    element.dataset.tags = p.tags.join(",")
    if p.public
      element.dataset.public = p.public

    buttons = document.createElement "div"
    buttons.classList.add "buttons"
    element.appendChild buttons
    
    if p.size
      size = @displayByteSize(p.size)
      sizepill = document.createElement "div"
      sizepill.innerText = size
      sizepill.classList.add "pill","bg-blue","shadow5",'marginbottom10','marginright10'
      buttons.appendChild(sizepill)

    if p.public
      pill = document.createElement "div"
      pill.innerHTML = """<i class="fa fa-eye"></i> """ + @app.translator.get "public"
      pill.classList.add "pill","bg-purple","shadow5",'marginbottom10'
      buttons.appendChild pill

    export_href = "/#{p.owner.nick}/#{p.slug}/#{p.code}/export/project/"
    export_button = document.createElement "div"
    export_button.classList.add "button","export","shadow5"
    export_button.innerHTML = "<a href='#{export_href}' download='#{p.slug}_files.zip'><i class='fa fa-download'></i> #{@app.translator.get("Export")}</a>"

    buttons.appendChild export_button

    export_button.addEventListener "click",(event)=>
      event.stopPropagation()
      event.stopImmediatePropagation()

    clone_button = document.createElement "div"
    clone_button.classList.add "button","clone","shadow5"
    clone_button.innerHTML = "<i class='fa fa-copy'></i> #{@app.translator.get("Clone")}"

    buttons.appendChild clone_button

    clone_button.addEventListener "click",(event)=>
      event.preventDefault()
      event.stopPropagation()
      event.stopImmediatePropagation()
      ConfirmDialog.confirm @app.translator.get("Do you want to clone this project?"),@app.translator.get("Clone"),@app.translator.get("Cancel"),()=>
        @app.cloneProject p

    delete_button = document.createElement "div"
    delete_button.classList.add "button","delete","shadow5"
    if p.owner.nick == @app.nick
      delete_button.innerHTML = "<i class='fa fa-trash-alt'></i> #{@app.translator.get("Delete")}"
    else
      delete_button.innerHTML = "<i class='fa fa-times'></i> #{@app.translator.get("Quit")}"

    buttons.appendChild delete_button

    delete_button.addEventListener "click",(event)=>
      event.preventDefault()
      event.stopPropagation()
      event.stopImmediatePropagation()
      msg = if p.owner.nick == @app.nick then @app.translator.get("Really delete this project? It will first be exported to your computer.") else @app.translator.get("Really quit this project?")
      ok = if p.owner.nick == @app.nick then @app.translator.get("Delete") else @app.translator.get("Quit")
      ConfirmDialog.confirm msg,ok,@app.translator.get("Cancel"),()=>
        @app.deleteProject p

    title = document.createElement "div"
    title.classList.add "project-title"
    title.innerText = p.title
    element.appendChild title

    element.appendChild document.createElement "br"

    icon = new Image
    icon.src = location.origin+"/#{p.owner.nick}/#{p.slug}/#{p.code}/icon.png"
    icon.classList.add "pixelated"
    element.appendChild icon

    if p.poster
      element.style.background = "linear-gradient(to bottom, hsla(200,20%,20%,0.6), hsla(200,20%,20%,0.9)),url(/#{p.owner.nick}/#{p.slug}/#{p.code}/poster.png)"
      element.style["background-size"] = "cover"
      element.style["background-opacity"] = .5

      icon.style.width = "104px"
      icon.style.height = "104px"
      icon.style["margin-top"] = "40px"
      icon.style["box-shadow"] = "0 0 10px 1px #000"

    element.addEventListener "click",(event)=>
      if not event.ctrlKey and not event.metaKey
        event.preventDefault()
        @app.openProject p

    element

  updateProjects:()->
    list = @get("project-list")
    list.innerHTML = ""
    return if not @app.projects?

    document.querySelector("#projects-search input").value = ""
    @app.projects.sort (a,b)-> b.last_modified-a.last_modified

    pending = []
    count = 0

    for p in @app.projects
      if p.owner.nick == @app.nick or p.accepted
        element = @createProjectBox p
        list.appendChild element
        count++
      else
        pending.push p

    if count == 0
      h2 = document.createElement "h2"
      h2.innerHTML = @app.translator.get("Your projects will be displayed here.")+"<br />"+@app.translator.get("Time to create your first project!")
      list.appendChild h2

    if pending.length>0
      div = document.createElement "div"
      div.classList.add "project-invites-list"

      div.innerHTML = "<h2><i class='fa fa-users'></i> Pending invitations</h2>"

      for p in pending
        e = document.createElement "div"
        e.classList.add "invite"

        e.innerHTML = """
        <div class="buttons">
           <div class="accept" title="Accept" onclick="app.appui.acceptInvite(#{p.id})"><i class="fa fa-check"></i></div><div class="reject" title="Reject" onclick="app.appui.rejectInvite(#{p.id})"><i class="fa fa-times"></i></div>
        </div>
        <img src="/#{p.owner.nick}/#{p.slug}/#{p.code}/icon.png"/> #{p.title} by #{p.owner.nick}
        """

        div.appendChild e



      list.insertBefore div,list.firstChild
      ## create list of projects to accept or reject

    if @logged_callback?
      c = @logged_callback
      @logged_callback = null
      c()
    else
      @app.app_state.projectsFetched()

    return

  acceptInvite:(projectid)->
    for p in @app.projects
      if p.id == projectid and p.owner.nick != @app.nick and not p.accepted
        @app.client.sendRequest
          name: "accept_invite"
          project: projectid
    return

  rejectInvite:(projectid)->
    for p in @app.projects
      if p.id == projectid and p.owner.nick != @app.nick
        @app.client.sendRequest
          name: "remove_project_user"
          user: @app.nick
          project: projectid
    return

  setProject:(@project,useraction=true)->
    @updateProjectTitle()
    @get("project-icon").src = location.origin+"/#{@project.owner.nick}/#{@project.slug}/#{@project.code}/icon.png"
    tab = "code"
    if @project.tabs? and not @app.tab_manager.isTabActive "code"
      tab = "options"
      for t in @sections
        if @app.tab_manager.isTabActive t
          tab = t
          break
      
    @setSection tab,useraction

    @show "projectview"
    @hide "myprojects"
    @project.addListener @
    @code_splitbar.initPosition(50)
    @debug_splitbar.closed2 = true
    @debug_splitbar.update()
    @runtime_splitbar.initPosition(50)
    @server_splitbar.initPosition(50)
    @app.runwindow.terminal.start()
    @updateActiveUsers()
    @doc_splitbar.initPosition(50)

  updateProjectTitle:()->
    if @project?
      html = @project.title
      if @project.public
        html += """ <div class="pill bg-purple shadow5 marginleft10"><i class="fa fa-eye"></i> #{@app.translator.get("public")}</div>"""
      @get("project-name").innerHTML = html
      
  projectUpdate:(change)->
    if change == "spritelist"
      icon = @project.getSprite "icon"
      if icon?
        icon.addImage @get("project-icon"),32

        img = document.querySelector "#project-box-#{@project.slug} img"
        if img?
          icon.addImage img,144
    else if change == "title" or change == "public"
      @updateProjectTitle()
    else if change == "locks"
      @updateActiveUsers()

  updateActiveUsers:()->
    element = document.querySelector(".projectheader #active-project-users")
    list = element.childNodes
    names = {}
    for i in [list.length-1..0] by -1
      e = list[i]
      name = e.id.split("-")[2]
      if not @project.friends[name]?
        element.removeChild(e)
      else
        names[name] = true

    for key of @project.friends
      if not names[key]
        div = document.createElement "div"
        div.style = "background:#{@createFriendColor(key)}"
        div.id = "active-user-#{key}"
        i = document.createElement "i"
        i.classList.add "fa"
        i.classList.add "fa-user"
        div.appendChild i
        span = document.createElement "span"
        span.innerText = key
        div.appendChild span
        element.appendChild div

    return

  createFriendColor:(friend)->
    seed = 137
    for i in [0..friend.length-1] by 1
      seed = (seed+friend.charCodeAt(i)*31+97)%360
    return "hsl(#{seed},50%,50%)"

  startSaveStatus:()->
    @savetick = 0
    setInterval (()=>@checkSaveStatus()),500

  checkSaveStatus:()->
    return if not @project?
    e = document.getElementById("save-status")
    switch @save_status
      when "saving"
        if @project.pending_changes.length == 0
          @save_status = "saved"
          e.classList.remove "fa-ellipsis-h"
          e.classList.add "fa-check"
          e.style.color = "hsl(160,50%,70%)"
          e.style.opacity = 1
          e.style.transform = "scale(1.1)"
        else
          @savetick = (@savetick+1)%2
          t = .9+@savetick*.2
          e.style.transform = "scale(#{t})"
      when "saved"
        e.style.opacity = 0
        e.style.transform = "scale(.9)"
        @save_status = ""
      else
        if @project.pending_changes.length > 0
          @save_status = "saving"
          e.classList.add "fa-ellipsis-h"
          e.classList.remove "fa-check"
          e.style.color = "hsl(0,50%,70%)"
          e.style.opacity = 1
          e.style.transform = "scale(1)"

  toggleTerms:()->
    if @terms_shown
      @terms_shown = false
      @get("create-account-terms").style.display = "none"
    else
      @terms_shown = true
      @get("create-account-terms").style.display = "block"
      @app.about.load "terms",(text)=>
        @get("create-account-terms").innerHTML = DOMPurify.sanitize marked text

  showNotification:(text)->
    document.querySelector("#notification-bubble span").innerText = text
    document.getElementById("notification-container").style.transform = "translateY(0px)"
    setTimeout (()=>
      document.getElementById("notification-container").style.transform = "translateY(-150px)"
      ),5000

  setLanguage:(lang)->
    return if document.cookie? and document.cookie.indexOf("language=#{lang}")>=0
    date = new Date()
    date.setTime(date.getTime()+1000*3600*24*60)
    document.cookie = "language=#{lang};expires=#{date.toUTCString()};path=/"

    window.location = location.origin+(if lang != "en" then "/#{lang}/" else "")  #+"?t=#{Date.now()}"

  displayByteSize:(size)->
    if size<1000
      return "#{size} #{@app.translator.get("Bytes")}"
    else if size<10000
      return "#{(size/1000).toFixed(1)} #{@app.translator.get("Kb")}"
    else if size<1000000
      return "#{Math.floor(size/1000)} #{@app.translator.get("Kb")}"
    else if size<10000000
      return "#{(size/1000000).toFixed(1)} #{@app.translator.get("Mb")}"
    else if size<1000000000
      return "#{Math.floor(size/1000000)} #{@app.translator.get("Mb")}"
    else
      return "#{(size/1000000000).toFixed(1)} #{@app.translator.get("Gb")}"

  createUserTag:(nick,tier,pic=false,picmargin)->
    div = document.createElement "a"
    div.classList.add "usertag"
    if tier
      div.classList.add tier

    i = document.createElement "i"
    i.classList.add "fa"
    i.classList.add "fa-user"

    div.appendChild i
    span = document.createElement "span"
    span.innerText = nick
    div.appendChild span

    if tier
      icon = new Image
      icon.src = location.origin+"/microstudio/patreon/badges/sprites/#{tier}.png"
      icon.classList.add "pixelated"
      icon.style = "width: 32px; height: 32px;"
      icon.alt = icon.title = @app.getTierName tier
      div.appendChild icon

    div.href = "/#{nick}/"
    div.target = "_blank"

    div.addEventListener "click",(event)->event.stopPropagation()

    if pic
      pic = document.createElement "img"
      pic.src = "/#{nick}.png"
      pic.classList.add "profile"
      div.appendChild pic

      if picmargin
        div.style["margin-left"] = "#{picmargin}px"

    div

  setImportProgress:(progress)->
    document.getElementById("import-project-button").innerHTML = """<i class="fa fa-upload"></i> Uploading... """
    progress = Math.round(progress)
    document.getElementById("import-project-button").style.background = "linear-gradient(90deg,hsl(200,50%,40%) 0%,hsl(200,50%,40%) #{progress}%,hsl(200,20%,20%) #{progress}%)"

  resetImportButton:()->
    document.getElementById("import-project-button").innerHTML = """<i class="fa fa-upload"></i> #{@app.translator.get("Import Project")}"""
    document.getElementById("import-project-button").style.removeProperty "background"

  bumpElement:(select)->
    element = document.querySelector select
    if element?
      start = Date.now()
      interval = setInterval (()->
        t = (Date.now()-start)/300
        if t >= 1
          element.style.transform = "none"
          clearInterval interval
        else
          t = Math.pow(t,.8)
          s = 1+.5*Math.sin(t*Math.PI)
          d = -.5*Math.sin(t*Math.PI)*20
          element.style.transform = "scale(#{s}) rotateZ(#{d}deg)"
        ),16

  createFullscreenFeatures:()->
    button = document.getElementById("project-fullscreen")
    button.addEventListener "click",()=>
      if document.fullscreenElement
        document.exitFullscreen()
      else
        document.getElementById("projectview").requestFullscreen()
        document.getElementById("projectview").style.background = "hsl(200,20%,15%)"

    window.addEventListener "fullscreenchange",()=>
      if document.fullscreenElement
        button.classList.remove "fa-expand"
        button.classList.add "fa-compress"
      else
        button.classList.add "fa-expand"
        button.classList.remove "fa-compress"
        document.getElementById("projectview").style.background = "none"


  createMainMenuFunction:()->
    button = document.getElementById("main-menu-button")
    menu = document.querySelector ".titlemenu"
    closing = false
    displayed = false

    bump = ()=>
      t = Date.now()
      f = ()=>
        tt = Date.now()-t
        if tt < 250
          tt = 1-tt/250
          tt = Math.pow(tt,2)
          rr = tt
          tt = 1+tt*.5
          button.style.transform = "scale(#{tt},#{tt}) rotate(#{-rr*10}deg)"
          setTimeout f,16
        else
          button.style.transform = "none"

      f()

    button.addEventListener "click",(event)=>
      if menu.style.left != "0%" and not closing
        menu.style.left = "0%"
        bump()
      else
        menu.style.left = "-100%"
        bump()

    document.addEventListener "mouseup",()=>
      if button.offsetParent? and menu.style.left != "-100%"
        menu.style.left = "-100%"
        closing = true
        bump()
      else
        closing = false

    resize = ()=>
      if not button.offsetParent?
        menu.style.left = "0px"
        displayed = false
      else if menu.style.left != "0%"
        menu.style.left = "-100%"
        if not displayed
          displayed = true
          bump()

    window.addEventListener "resize",resize

    resize()

  createProjectSideBarCollapse:()->
    collapse_time = 0
    resize_until = Date.now()

    @makeProjectSideBarVisible = ()=>
      if document.getElementById("projectview").classList.contains "sidebar-collapsed"
        document.getElementById("projectview").classList.remove "sidebar-collapsed"
        window.dispatchEvent(new Event('resize'))
      if window.innerWidth < 600
        collapse_time = Date.now() + 3000

    window.addEventListener "resize",()=>
      if not document.getElementById("projectview").classList.contains("sidebar-collapsed") and window.innerWidth < 600
        collapse_time = Date.now() + 3000
      else if document.getElementById("projectview").classList.contains("sidebar-collapsed") and window.innerWidth >= 600
        @makeProjectSideBarVisible()

    setInterval (()=>
      if Date.now() < resize_until
        window.dispatchEvent(new Event('resize'))
        
      if collapse_time and Date.now() > collapse_time
        collapse_time = 0
        if window.innerWidth < 600
          document.getElementById("projectview").classList.add "sidebar-collapsed"
          window.dispatchEvent(new Event('resize'))
    ),500
      

  createProjectLikesButton:(element,project)->
    e = element.querySelector(".likes-button")
    if e
      e.parentNode.removeChild(e)
  
    likes = document.createElement "div"
    likes.classList.add "likes-button"
    likes.innerHTML = "<i class='fa fa-thumbs-up'></i> "+project.likes
    likes.classList.add("liked") if project.liked
    element.appendChild likes

    likes.addEventListener "click",()=>
      event.stopImmediatePropagation()
      if not @app.user.flags.validated
        return alert(@app.translator.get("Validate your e-mail address to enable votes."))
      @app.client.sendRequest {
        name:"toggle_like"
        project: project.id
      },(msg)=>
        if msg.name == "project_likes"
          project.likes = msg.likes
          project.liked = msg.liked
          @createProjectLikesButton(element,project)
