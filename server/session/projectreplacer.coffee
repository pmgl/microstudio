JSZip = require "jszip"
JobQueue = require __dirname+"/../app/jobqueue.js"

MAX_EXTRACTED_SIZE = 300000000
THUMBNAILS_ALLOWANCE = 20000000
MAX_ENTRIES = 10000

FOLDERS = ["ms","sprites","maps","sounds","music","doc","assets"]
THUMBNAIL_FOLDERS = ["sounds_th","music_th","assets_th"]
SETTINGS = ["type","language","graphics","orientation","aspect","networking","libs","tabs","plugins","libraries"]

FILE_REGEX = /^(ms|sprites|maps|sounds|music|doc|assets)\/([a-z0-9_]{1,40}(?:[-\/][a-z0-9_]{1,40}){0,10})\.(ms|js|py|lua|png|json|wav|mp3|ogg|flac|md|glb|obj|jpg|ttf|txt|csv|wasm)$/
THUMBNAIL_REGEX = /^(sounds_th|music_th|assets_th)\/([a-z0-9_]{1,40}(?:[-\/][a-z0-9_]{1,40}){0,10})\.png$/
SYSTEM_FILE_REGEX = /(^|\/)(__MACOSX\/|\.|Thumbs\.db$|desktop\.ini$)/i

class @ProjectReplacer
  constructor:(@project,@user)->
    @manager = @project.manager
    @storage = @project.content.files
    @files = {}
    @thumbnails = {}
    @ignored = []
    @extracted_size = 0
    @created = Date.now()

  prepare:(buffer,callback,error)->
    zip = new JSZip
    zip.loadAsync(buffer).then ((contents)=>
      @readZip contents,callback,error
    ),()=>
      error "Malformed ZIP file"
    .catch (err)=>
      console.error err
      error "Project import failed"

  readZip:(zip,callback,error)->
    names = []
    for name,entry of zip.files
      names.push name if not entry.dir and not SYSTEM_FILE_REGEX.test(name)

    return error "Too many files in ZIP file" if names.length>MAX_ENTRIES

    root = @findRoot names
    return error "This ZIP file is not a project export: project.json is missing" if not root?

    size_limit = @getSizeLimit()
    @extraction_limit = Math.min MAX_EXTRACTED_SIZE,size_limit+THUMBNAILS_ALLOWANCE

    @extract zip.files[root+"project.json"],((content)=>
      try
        @info = JSON.parse content.toString("utf8").replace(/^﻿/,"")
      catch err
        return error "Incorrect JSON data"

      return error "Incorrect JSON data" if not @isObject @info

      queue = new JobQueue ()=>
        return error "This ZIP file doesn't contain any project file" if Object.keys(@files).length == 0

        size = 0
        for file,data of @files
          size += data.length
        return error "storage space exceeded" if size>size_limit

        @compare (changes)=>
          callback @getSummary changes

      for name in names
        if name != root+"project.json"
          do (name)=>
            queue.add ()=>
              @readEntry zip.files[name],name,root,(()=>queue.next()),error

      queue.start()
    ),error

  findRoot:(names)->
    return "" if names.indexOf("project.json")>=0

    roots = []
    for name in names
      if /^[^\/]+\/project\.json$/.test name
        roots.push name.split("/")[0]+"/"

    if roots.length == 1 then roots[0] else null

  readEntry:(entry,name,root,callback,error)->
    if name.startsWith root
      name = name.substring root.length
      if THUMBNAIL_REGEX.test name
        table = @thumbnails
        dest = @getFileName name
      else if FILE_REGEX.test name
        table = @files
        dest = @getFileName name

    if not dest? or table[dest]?
      @ignored.push name
      return callback()

    @extract entry,((content)=>
      table[dest] = content
      callback()
    ),error

  getFileName:(name)->
    s = name.split "/"
    folder = s[0]
    file = s.slice(1).join("-").split(".")
    ext = file[1]
    if ext in ["js","py","lua"]
      return null if folder != "ms"
      ext = "ms"
    "#{folder}/#{file[0]}.#{ext}"

  extract:(entry,callback,error)->
    chunks = []
    stopped = false
    stream = entry.nodeStream()

    stream.on "data",(chunk)=>
      return if stopped
      @extracted_size += chunk.length
      if @extracted_size>@extraction_limit
        stopped = true
        stream.pause()
        error "storage space exceeded"
      else
        chunks.push chunk

    stream.on "error",()=>
      return if stopped
      stopped = true
      error "Malformed ZIP file"

    stream.on "end",()=>
      return if stopped
      stopped = true
      callback Buffer.concat chunks

  getSizeLimit:()->
    current = @project.getSize()
    others = @user.getTotalSize()-current
    Math.max current,@user.max_storage-others

  path:(file)->
    "#{@project.owner.id}/#{@project.id}/#{file}"

  listAll:(folders,callback)->
    list = []
    queue = new JobQueue ()=>callback list
    for folder in folders
      do (folder)=>
        queue.add ()=>
          @storage.list @path(folder),(files)=>
            files = files or []
            for f in files
              list.push "#{folder}/#{f}" if not f.startsWith "."
            queue.next()
    queue.start()

  write:(file,content,callback,error)->
    @storage.write @path(file),content,()=>
      @storage.read @path(file),"binary",(data)=>
        if data? and data.equals content
          callback()
        else
          error "The files could not be written"

  compare:(callback)->
    changes =
      added: []
      changed: []
      deleted: []

    @listAll FOLDERS,(existing)=>
      for file in existing
        changes.deleted.push file if not @files[file]?

      queue = new JobQueue ()=>callback changes
      for file,content of @files
        if existing.indexOf(file)<0
          changes.added.push file
        else
          do (file,content)=>
            queue.add ()=>
              @storage.read @path(file),"binary",(data)=>
                if not data? or not data.equals(content) or @propertiesChanged(file)
                  changes.changed.push file
                queue.next()
      queue.start()

  isObject:(value)->
    value? and typeof value == "object" and not Array.isArray value

  isIdentifier:(value)->
    typeof value == "string" and /^[a-zA-Z0-9_.>]{1,50}$/.test value

  getImportedInfo:(file)->
    if @isObject(@info.files) and @isObject(@info.files[file])
      @info.files[file]
    else
      null

  getNewProperties:(file)->
    info = @getImportedInfo file
    if info?
      if @isObject info.properties then info.properties else {}
    else
      @manager.getFileProperties file

  propertiesChanged:(file)->
    JSON.stringify(@getNewProperties(file)) != JSON.stringify(@manager.getFileProperties(file))

  getNewVersion:(file)->
    info = @getImportedInfo file
    version = if info? then info.version else 0
    version = 0 if not Number.isInteger(version) or version<0 or version>1000000000
    Math.max 1,version,@manager.getFileVersion(file)+1

  isValidSetting:(key,value)->
    switch key
      when "networking"
        typeof value == "boolean"

      when "libs"
        return false if not Array.isArray(value) or value.length>20
        for v in value
          return false if not @isIdentifier v
        true

      when "tabs"
        return false if not @isObject value
        for id,v of value
          return false if not @isIdentifier(id) or typeof v != "boolean"
        true

      when "plugins","libraries"
        return false if not @isObject value
        for id,v of value
          return false if not /^[0-9]+$/.test(id) or not @isObject(v)
          return false if v.folder? and (typeof v.folder != "string" or v.folder.length>200)
        true

      else
        @isIdentifier value

  getChangedSettings:()->
    settings = {}
    for key in SETTINGS
      value = @info[key]
      if value? and @isValidSetting key,value
        current = @project[key]
        current = current or false if key == "networking"
        settings[key] = value if JSON.stringify(value) != JSON.stringify(current)
    settings

  getSummary:(changes)->
    title: if typeof @info.title == "string" then @info.title.substring(0,100) else ""
    slug: if typeof @info.slug == "string" then @info.slug.substring(0,100) else ""
    outdated: typeof @info.last_modified == "number" and @project.last_modified>@info.last_modified
    added: changes.added
    changed: changes.changed
    deleted: changes.deleted
    ignored: @ignored
    settings: Object.keys @getChangedSettings()

  apply:(session,callback,error)->
    return error "Another import is already in progress" if @manager.replacing
    @manager.replacing = true

    @compare (changes)=>
      @applyChanges session,changes,(()=>
        @manager.replacing = false
        callback()
      ),(message)=>
        @manager.replacing = false
        error message

  applyChanges:(session,changes,callback,error)->
    return error "Project not found" if @project.deleted

    written = changes.added.concat changes.changed
    infos = {}
    for file,info of @project.files
      infos[file] = info

    fail = (message)=>
      @saveFileInfos infos
      error message

    queue = new JobQueue ()=>
      for file of infos
        delete infos[file] if not @files[file]?

      @saveFileInfos infos
      @applySettings session
      @propagate session,written,changes.deleted
      callback()

    for file in written
      do (file)=>
        queue.add ()=>
          properties = @getNewProperties file
          version = @getNewVersion file
          @write file,@files[file],(()=>
            infos[file] =
              version: version
              size: @files[file].length
            infos[file].properties = properties if Object.keys(properties).length>0
            queue.next()
          ),fail

    for file of @thumbnails
      if @hasSourceFile file
        do (file)=>
          queue.add ()=>
            @write file,@thumbnails[file],(()=>queue.next()),fail

    for file in changes.deleted
      do (file)=>
        queue.add ()=>
          @storage.delete @path(file),()=>queue.next()

    queue.add ()=>
      @listAll THUMBNAIL_FOLDERS,(list)=>
        for file in list
          if not @hasSourceFile file
            do (file)=>
              queue.add ()=>
                @storage.delete @path(file),()=>queue.next()
        queue.next()

    queue.start()

  hasSourceFile:(thumbnail)->
    if not @thumbnail_table?
      @thumbnail_table = {}
      for file of @files
        s = file.split "/"
        @thumbnail_table["#{s[0]}_th/#{s[1].split(".")[0]}.png"] = true

    @thumbnail_table[thumbnail]?

  saveFileInfos:(infos)->
    @project.set "files",infos
    @project.update_project_size = true
    @project.touch()

  applySettings:(session)->
    settings = @getChangedSettings()
    for key,value of settings
      if key == "type"
        @project.content.setProjectType @project,value
      else
        @project.set key,value

    @manager.propagateOptions session if Object.keys(settings).length>0
    return

  propagate:(session,written,deleted)->
    for user in @manager.users
      if user? and user != session and @manager.canRead user.user
        user.send
          name: "project_replaced"
          project: @project.id

    for listener in @manager.listeners
      if listener? and listener.canListenTo @project
        for file in written
          s = file.split "/"
          content = if s[0] in ["ms","maps"] then @files[file].toString("utf8") else undefined
          listener.sendProjectFileUpdated s[0],s[1].split(".")[0],@manager.getFileVersion(file),content,@manager.getFileProperties(file)
        for file in deleted
          s = file.split "/"
          listener.sendProjectFileDeleted s[0],s[1]
    return

module.exports = @ProjectReplacer
