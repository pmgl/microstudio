var FILE_REGEX, FOLDERS, JSZip, JobQueue, MAX_ENTRIES, MAX_EXTRACTED_SIZE, SETTINGS, SYSTEM_FILE_REGEX, THUMBNAILS_ALLOWANCE, THUMBNAIL_FOLDERS, THUMBNAIL_REGEX;

JSZip = require("jszip");

JobQueue = require(__dirname + "/../app/jobqueue.js");

MAX_EXTRACTED_SIZE = 300000000;

THUMBNAILS_ALLOWANCE = 20000000;

MAX_ENTRIES = 10000;

FOLDERS = ["ms", "sprites", "maps", "sounds", "music", "doc", "assets"];

THUMBNAIL_FOLDERS = ["sounds_th", "music_th", "assets_th"];

SETTINGS = ["type", "language", "graphics", "orientation", "aspect", "networking", "libs", "tabs", "plugins", "libraries"];

FILE_REGEX = /^(ms|sprites|maps|sounds|music|doc|assets)\/([a-z0-9_]{1,40}(?:[-\/][a-z0-9_]{1,40}){0,10})\.(ms|js|py|lua|png|json|wav|mp3|ogg|flac|md|glb|obj|jpg|ttf|txt|csv|wasm)$/;

THUMBNAIL_REGEX = /^(sounds_th|music_th|assets_th)\/([a-z0-9_]{1,40}(?:[-\/][a-z0-9_]{1,40}){0,10})\.png$/;

SYSTEM_FILE_REGEX = /(^|\/)(__MACOSX\/|\.|Thumbs\.db$|desktop\.ini$)/i;

this.ProjectReplacer = class ProjectReplacer {
  constructor(project, user1) {
    this.project = project;
    this.user = user1;
    this.manager = this.project.manager;
    this.storage = this.project.content.files;
    this.files = {};
    this.thumbnails = {};
    this.ignored = [];
    this.extracted_size = 0;
    this.created = Date.now();
  }

  prepare(buffer, callback, error) {
    var zip;
    zip = new JSZip;
    return zip.loadAsync(buffer).then(((contents) => {
      return this.readZip(contents, callback, error);
    }), () => {
      return error("Malformed ZIP file");
    }).catch((err) => {
      console.error(err);
      return error("Project import failed");
    });
  }

  readZip(zip, callback, error) {
    var entry, name, names, ref, root, size_limit;
    names = [];
    ref = zip.files;
    for (name in ref) {
      entry = ref[name];
      if (!entry.dir && !SYSTEM_FILE_REGEX.test(name)) {
        names.push(name);
      }
    }
    if (names.length > MAX_ENTRIES) {
      return error("Too many files in ZIP file");
    }
    root = this.findRoot(names);
    if (root == null) {
      return error("This ZIP file is not a project export: project.json is missing");
    }
    size_limit = this.getSizeLimit();
    this.extraction_limit = Math.min(MAX_EXTRACTED_SIZE, size_limit + THUMBNAILS_ALLOWANCE);
    return this.extract(zip.files[root + "project.json"], ((content) => {
      var err, i, len, queue;
      try {
        this.info = JSON.parse(content.toString("utf8").replace(/^﻿/, ""));
      } catch (error1) {
        err = error1;
        return error("Incorrect JSON data");
      }
      if (!this.isObject(this.info)) {
        return error("Incorrect JSON data");
      }
      queue = new JobQueue(() => {
        var data, file, ref1, size;
        if (Object.keys(this.files).length === 0) {
          return error("This ZIP file doesn't contain any project file");
        }
        size = 0;
        ref1 = this.files;
        for (file in ref1) {
          data = ref1[file];
          size += data.length;
        }
        if (size > size_limit) {
          return error("storage space exceeded");
        }
        return this.compare((changes) => {
          return callback(this.getSummary(changes));
        });
      });
      for (i = 0, len = names.length; i < len; i++) {
        name = names[i];
        if (name !== root + "project.json") {
          ((name) => {
            return queue.add(() => {
              return this.readEntry(zip.files[name], name, root, (() => {
                return queue.next();
              }), error);
            });
          })(name);
        }
      }
      return queue.start();
    }), error);
  }

  findRoot(names) {
    var i, len, name, roots;
    if (names.indexOf("project.json") >= 0) {
      return "";
    }
    roots = [];
    for (i = 0, len = names.length; i < len; i++) {
      name = names[i];
      if (/^[^\/]+\/project\.json$/.test(name)) {
        roots.push(name.split("/")[0] + "/");
      }
    }
    if (roots.length === 1) {
      return roots[0];
    } else {
      return null;
    }
  }

  readEntry(entry, name, root, callback, error) {
    var dest, table;
    if (name.startsWith(root)) {
      name = name.substring(root.length);
      if (THUMBNAIL_REGEX.test(name)) {
        table = this.thumbnails;
        dest = this.getFileName(name);
      } else if (FILE_REGEX.test(name)) {
        table = this.files;
        dest = this.getFileName(name);
      }
    }
    if ((dest == null) || (table[dest] != null)) {
      this.ignored.push(name);
      return callback();
    }
    return this.extract(entry, ((content) => {
      table[dest] = content;
      return callback();
    }), error);
  }

  getFileName(name) {
    var ext, file, folder, s;
    s = name.split("/");
    folder = s[0];
    file = s.slice(1).join("-").split(".");
    ext = file[1];
    if (ext === "js" || ext === "py" || ext === "lua") {
      if (folder !== "ms") {
        return null;
      }
      ext = "ms";
    }
    return `${folder}/${file[0]}.${ext}`;
  }

  extract(entry, callback, error) {
    var chunks, stopped, stream;
    chunks = [];
    stopped = false;
    stream = entry.nodeStream();
    stream.on("data", (chunk) => {
      if (stopped) {
        return;
      }
      this.extracted_size += chunk.length;
      if (this.extracted_size > this.extraction_limit) {
        stopped = true;
        stream.pause();
        return error("storage space exceeded");
      } else {
        return chunks.push(chunk);
      }
    });
    stream.on("error", () => {
      if (stopped) {
        return;
      }
      stopped = true;
      return error("Malformed ZIP file");
    });
    return stream.on("end", () => {
      if (stopped) {
        return;
      }
      stopped = true;
      return callback(Buffer.concat(chunks));
    });
  }

  getSizeLimit() {
    var current, others;
    current = this.project.getSize();
    others = this.user.getTotalSize() - current;
    return Math.max(current, this.user.max_storage - others);
  }

  path(file) {
    return `${this.project.owner.id}/${this.project.id}/${file}`;
  }

  listAll(folders, callback) {
    var folder, i, len, list, queue;
    list = [];
    queue = new JobQueue(() => {
      return callback(list);
    });
    for (i = 0, len = folders.length; i < len; i++) {
      folder = folders[i];
      ((folder) => {
        return queue.add(() => {
          return this.storage.list(this.path(folder), (files) => {
            var f, j, len1;
            files = files || [];
            for (j = 0, len1 = files.length; j < len1; j++) {
              f = files[j];
              if (!f.startsWith(".")) {
                list.push(`${folder}/${f}`);
              }
            }
            return queue.next();
          });
        });
      })(folder);
    }
    return queue.start();
  }

  write(file, content, callback, error) {
    return this.storage.write(this.path(file), content, () => {
      return this.storage.read(this.path(file), "binary", (data) => {
        if ((data != null) && data.equals(content)) {
          return callback();
        } else {
          return error("The files could not be written");
        }
      });
    });
  }

  compare(callback) {
    var changes;
    changes = {
      added: [],
      changed: [],
      deleted: []
    };
    return this.listAll(FOLDERS, (existing) => {
      var content, file, i, len, queue, ref;
      for (i = 0, len = existing.length; i < len; i++) {
        file = existing[i];
        if (this.files[file] == null) {
          changes.deleted.push(file);
        }
      }
      queue = new JobQueue(() => {
        return callback(changes);
      });
      ref = this.files;
      for (file in ref) {
        content = ref[file];
        if (existing.indexOf(file) < 0) {
          changes.added.push(file);
        } else {
          ((file, content) => {
            return queue.add(() => {
              return this.storage.read(this.path(file), "binary", (data) => {
                if ((data == null) || !data.equals(content) || this.propertiesChanged(file)) {
                  changes.changed.push(file);
                }
                return queue.next();
              });
            });
          })(file, content);
        }
      }
      return queue.start();
    });
  }

  isObject(value) {
    return (value != null) && typeof value === "object" && !Array.isArray(value);
  }

  isIdentifier(value) {
    return typeof value === "string" && /^[a-zA-Z0-9_.>]{1,50}$/.test(value);
  }

  getImportedInfo(file) {
    if (this.isObject(this.info.files) && this.isObject(this.info.files[file])) {
      return this.info.files[file];
    } else {
      return null;
    }
  }

  getNewProperties(file) {
    var info;
    info = this.getImportedInfo(file);
    if (info != null) {
      if (this.isObject(info.properties)) {
        return info.properties;
      } else {
        return {};
      }
    } else {
      return this.manager.getFileProperties(file);
    }
  }

  propertiesChanged(file) {
    return JSON.stringify(this.getNewProperties(file)) !== JSON.stringify(this.manager.getFileProperties(file));
  }

  getNewVersion(file) {
    var info, version;
    info = this.getImportedInfo(file);
    version = info != null ? info.version : 0;
    if (!Number.isInteger(version) || version < 0 || version > 1000000000) {
      version = 0;
    }
    return Math.max(1, version, this.manager.getFileVersion(file) + 1);
  }

  isValidSetting(key, value) {
    var i, id, len, v;
    switch (key) {
      case "networking":
        return typeof value === "boolean";
      case "libs":
        if (!Array.isArray(value) || value.length > 20) {
          return false;
        }
        for (i = 0, len = value.length; i < len; i++) {
          v = value[i];
          if (!this.isIdentifier(v)) {
            return false;
          }
        }
        return true;
      case "tabs":
        if (!this.isObject(value)) {
          return false;
        }
        for (id in value) {
          v = value[id];
          if (!this.isIdentifier(id) || typeof v !== "boolean") {
            return false;
          }
        }
        return true;
      case "plugins":
      case "libraries":
        if (!this.isObject(value)) {
          return false;
        }
        for (id in value) {
          v = value[id];
          if (!/^[0-9]+$/.test(id) || !this.isObject(v)) {
            return false;
          }
          if ((v.folder != null) && (typeof v.folder !== "string" || v.folder.length > 200)) {
            return false;
          }
        }
        return true;
      default:
        return this.isIdentifier(value);
    }
  }

  getChangedSettings() {
    var current, i, key, len, settings, value;
    settings = {};
    for (i = 0, len = SETTINGS.length; i < len; i++) {
      key = SETTINGS[i];
      value = this.info[key];
      if ((value != null) && this.isValidSetting(key, value)) {
        current = this.project[key];
        if (key === "networking") {
          current = current || false;
        }
        if (JSON.stringify(value) !== JSON.stringify(current)) {
          settings[key] = value;
        }
      }
    }
    return settings;
  }

  getSummary(changes) {
    return {
      title: typeof this.info.title === "string" ? this.info.title.substring(0, 100) : "",
      slug: typeof this.info.slug === "string" ? this.info.slug.substring(0, 100) : "",
      outdated: typeof this.info.last_modified === "number" && this.project.last_modified > this.info.last_modified,
      added: changes.added,
      changed: changes.changed,
      deleted: changes.deleted,
      ignored: this.ignored,
      settings: Object.keys(this.getChangedSettings())
    };
  }

  apply(session, callback, error) {
    if (this.manager.replacing) {
      return error("Another import is already in progress");
    }
    this.manager.replacing = true;
    return this.compare((changes) => {
      return this.applyChanges(session, changes, (() => {
        this.manager.replacing = false;
        return callback();
      }), (message) => {
        this.manager.replacing = false;
        return error(message);
      });
    });
  }

  applyChanges(session, changes, callback, error) {
    var fail, file, i, info, infos, j, len, len1, queue, ref, ref1, written;
    if (this.project.deleted) {
      return error("Project not found");
    }
    written = changes.added.concat(changes.changed);
    infos = {};
    ref = this.project.files;
    for (file in ref) {
      info = ref[file];
      infos[file] = info;
    }
    fail = (message) => {
      this.saveFileInfos(infos);
      return error(message);
    };
    queue = new JobQueue(() => {
      for (file in infos) {
        if (this.files[file] == null) {
          delete infos[file];
        }
      }
      this.saveFileInfos(infos);
      this.applySettings(session);
      this.propagate(session, written, changes.deleted);
      return callback();
    });
    for (i = 0, len = written.length; i < len; i++) {
      file = written[i];
      ((file) => {
        return queue.add(() => {
          var properties, version;
          properties = this.getNewProperties(file);
          version = this.getNewVersion(file);
          return this.write(file, this.files[file], (() => {
            infos[file] = {
              version: version,
              size: this.files[file].length
            };
            if (Object.keys(properties).length > 0) {
              infos[file].properties = properties;
            }
            return queue.next();
          }), fail);
        });
      })(file);
    }
    for (file in this.thumbnails) {
      if (this.hasSourceFile(file)) {
        ((file) => {
          return queue.add(() => {
            return this.write(file, this.thumbnails[file], (() => {
              return queue.next();
            }), fail);
          });
        })(file);
      }
    }
    ref1 = changes.deleted;
    for (j = 0, len1 = ref1.length; j < len1; j++) {
      file = ref1[j];
      ((file) => {
        return queue.add(() => {
          return this.storage.delete(this.path(file), () => {
            return queue.next();
          });
        });
      })(file);
    }
    queue.add(() => {
      return this.listAll(THUMBNAIL_FOLDERS, (list) => {
        var k, len2;
        for (k = 0, len2 = list.length; k < len2; k++) {
          file = list[k];
          if (!this.hasSourceFile(file)) {
            ((file) => {
              return queue.add(() => {
                return this.storage.delete(this.path(file), () => {
                  return queue.next();
                });
              });
            })(file);
          }
        }
        return queue.next();
      });
    });
    return queue.start();
  }

  hasSourceFile(thumbnail) {
    var file, s;
    if (this.thumbnail_table == null) {
      this.thumbnail_table = {};
      for (file in this.files) {
        s = file.split("/");
        this.thumbnail_table[`${s[0]}_th/${(s[1].split(".")[0])}.png`] = true;
      }
    }
    return this.thumbnail_table[thumbnail] != null;
  }

  saveFileInfos(infos) {
    this.project.set("files", infos);
    this.project.update_project_size = true;
    return this.project.touch();
  }

  applySettings(session) {
    var key, settings, value;
    settings = this.getChangedSettings();
    for (key in settings) {
      value = settings[key];
      if (key === "type") {
        this.project.content.setProjectType(this.project, value);
      } else {
        this.project.set(key, value);
      }
    }
    if (Object.keys(settings).length > 0) {
      this.manager.propagateOptions(session);
    }
  }

  propagate(session, written, deleted) {
    var content, file, i, j, k, l, len, len1, len2, len3, listener, ref, ref1, ref2, s, user;
    ref = this.manager.users;
    for (i = 0, len = ref.length; i < len; i++) {
      user = ref[i];
      if ((user != null) && user !== session && this.manager.canRead(user.user)) {
        user.send({
          name: "project_replaced",
          project: this.project.id
        });
      }
    }
    ref1 = this.manager.listeners;
    for (j = 0, len1 = ref1.length; j < len1; j++) {
      listener = ref1[j];
      if ((listener != null) && listener.canListenTo(this.project)) {
        for (k = 0, len2 = written.length; k < len2; k++) {
          file = written[k];
          s = file.split("/");
          content = (ref2 = s[0]) === "ms" || ref2 === "maps" ? this.files[file].toString("utf8") : void 0;
          listener.sendProjectFileUpdated(s[0], s[1].split(".")[0], this.manager.getFileVersion(file), content, this.manager.getFileProperties(file));
        }
        for (l = 0, len3 = deleted.length; l < len3; l++) {
          file = deleted[l];
          s = file.split("/");
          listener.sendProjectFileDeleted(s[0], s[1]);
        }
      }
    }
  }

};

module.exports = this.ProjectReplacer;
