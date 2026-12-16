class @ProjectReplace
  constructor:(@app)->
    @element = document.getElementById "project-option-replace"
    @button = document.getElementById "project-replace-button"
    @working = false

    @wait = document.createElement "div"
    @wait.classList.add "overlay","replace-wait"
    @wait_text = document.createElement "div"
    @wait.appendChild @wait_text

    @button.addEventListener "click",()=>
      return if @working
      input = document.createElement "input"
      input.type = "file"
      input.accept = ".zip,application/zip"
      input.addEventListener "change",(event)=>
        @start event.target.files[0] if event.target.files.length>=1
      input.click()

  projectOpened:()->
    @element.style.display = if @app.project.owner.nick == @app.nick then "block" else "none"

  start:(file)->
    return if @working
    if not file.name.toLowerCase().endsWith ".zip"
      return @app.appui.showNotification @app.translator.get "Please select a ZIP file"
    if file.size>100000000
      return @app.appui.showNotification @app.translator.get "File size limit exceeded"

    @project = @app.project
    @setWorking true

    @app.saveProjectChanges (saved)=>
      return @fail "Your latest changes could not be saved, please try again" if not saved

      reader = new FileReader()
      reader.addEventListener "error",()=>@fail "The file could not be read"
      reader.addEventListener "load",()=>@upload reader.result
      reader.readAsArrayBuffer file

  upload:(data)->
    return if not @checkProject()
    @app.client.sendUpload {
      name: "prepare_project_replacement"
      project: @project.id
    },data,((msg)=>
      return if not @checkProject()
      if msg.name == "project_replacement_ready"
        @confirmBackup msg.summary
      else
        @fail msg.error
    ),(progress)=>
      @progress()
      @wait_text.innerText = "#{@app.translator.get "Uploading..."} #{Math.round progress}%"

  confirmBackup:(summary)->
    if summary.added.length+summary.changed.length+summary.deleted.length+summary.settings.length == 0
      @cancel()
      text = "This ZIP file is identical to your project, there is nothing to change"
      if summary.ignored.length>0
        text = "Nothing to change. Some files were ignored because their name or type is not supported"
      @app.appui.showNotification @app.translator.get text
      return

    @stopWatching()
    ConfirmDialog.confirm @createSummary(summary),
      @app.translator.get("Export and continue"),
      @app.translator.get("Cancel"),
      (()=>@backup()),
      (()=>@cancel())

  backup:()->
    return if not @checkProject()
    @wait_text.innerText = @app.translator.get "Exporting your project..."
    @app.downloadProjectBackup @project,(filename)=>
      return if not @checkProject()
      return @fail "The export of your project failed. Nothing was replaced." if not filename?

      text = @app.translator.get("Your current project was exported to %FILE%. Please check that this file is in your downloads, then confirm the replacement.")
      text = @escape(text).replace "%FILE%",()=> "<b>#{@escape filename}</b>"
      ConfirmDialog.confirm text,
        @app.translator.get("Replace project"),
        @app.translator.get("Cancel"),
        (()=>@replace()),
        (()=>@cancel())

  replace:()->
    return if not @checkProject()
    @progress()
    @wait_text.innerText = @app.translator.get "Replacing files..."
    @app.client.sendRequest {
      name: "replace_project"
      project: @project.id
    },(msg)=>
      if msg.name == "project_replaced"
        @setWorking false
        @app.projectReplaced @project.id
        @app.appui.showNotification @app.translator.get "Your project was replaced successfully"
      else
        @fail msg.error

  checkProject:()->
    if not @working
      false
    else if @app.project != @project
      @cancel()
      false
    else
      true

  cancel:()->
    @app.client.sendRequest
      name: "cancel_project_replacement"
    @setWorking false

  fail:(error)->
    @setWorking false
    @app.appui.showNotification @app.translator.get(error or "Project import failed")

  progress:()->
    @stopWatching()
    @timeout = setTimeout (()=>
      @fail "No response from the server, please reload the page and check your project"
      ),120000

  stopWatching:()->
    clearTimeout @timeout if @timeout?
    @timeout = null

  setWorking:(@working)->
    @stopWatching()
    if @working
      @progress()
      document.activeElement.blur() if document.activeElement?
      @wait_text.innerText = @app.translator.get "Please wait..."
      document.body.appendChild @wait
      @wait.style.display = "block"
    else
      @wait.style.display = "none"

  escape:(text)->
    div = document.createElement "div"
    div.innerText = text
    div.innerHTML

  createSummary:(summary)->
    get = (text)=> @escape @app.translator.get text
    warnings = []

    compare = (text,imported,current)=>
      if imported != current
        text = get(text).replace("%IMPORTED%",()=> "<b>#{@escape imported}</b>")
        warnings.push text.replace("%CURRENT%",()=> "<b>#{@escape current}</b>")

    compare "The title is different: %IMPORTED% in the ZIP file, %CURRENT% here",summary.title,@project.title
    compare "The slug is different: %IMPORTED% in the ZIP file, %CURRENT% here",summary.slug,@project.slug
    if summary.outdated
      warnings.push get "This project was modified online after the ZIP file was exported. These modifications will be lost."

    html = "<h3>#{get "Replace the contents of this project?"}</h3>"

    if warnings.length>0
      html += "<div class='replace-warnings'>"
      html += "<p><i class='fa fa-exclamation-triangle'></i> #{w}</p>" for w in warnings
      html += "</div>"

    html += @createFileList get("Files added"),summary.added
    html += @createFileList get("Files changed"),summary.changed
    html += @createFileList get("Files deleted"),summary.deleted
    html += @createFileList get("Files ignored (name or type not supported)"),summary.ignored
    html += @createFileList get("Settings changed"),summary.settings

    html += "<p>#{get "The title, slug, description and public status of your project will not change."}</p>"
    html += "<p>#{get "Your current project will first be exported to your computer."}</p>"
    "<div class='replace-summary'>#{html}</div>"

  createFileList:(title,list)->
    return "" if list.length == 0
    items = (@escape(f.replace(/-/g,"/")) for f in list).join("<br>")
    "<details><summary>#{title}: <b>#{list.length}</b></summary><div>#{items}</div></details>"
