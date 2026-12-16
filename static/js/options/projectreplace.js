this.ProjectReplace = class ProjectReplace {
  constructor(app) {
    this.app = app;
    this.element = document.getElementById("project-option-replace");
    this.button = document.getElementById("project-replace-button");
    this.working = false;
    this.wait = document.createElement("div");
    this.wait.classList.add("overlay", "replace-wait");
    this.wait_text = document.createElement("div");
    this.wait.appendChild(this.wait_text);
    this.button.addEventListener("click", () => {
      var input;
      if (this.working) {
        return;
      }
      input = document.createElement("input");
      input.type = "file";
      input.accept = ".zip,application/zip";
      input.addEventListener("change", (event) => {
        if (event.target.files.length >= 1) {
          return this.start(event.target.files[0]);
        }
      });
      return input.click();
    });
  }

  projectOpened() {
    return this.element.style.display = this.app.project.owner.nick === this.app.nick ? "block" : "none";
  }

  start(file) {
    if (this.working) {
      return;
    }
    if (!file.name.toLowerCase().endsWith(".zip")) {
      return this.app.appui.showNotification(this.app.translator.get("Please select a ZIP file"));
    }
    if (file.size > 100000000) {
      return this.app.appui.showNotification(this.app.translator.get("File size limit exceeded"));
    }
    this.project = this.app.project;
    this.setWorking(true);
    return this.app.saveProjectChanges((saved) => {
      var reader;
      if (!saved) {
        return this.fail("Your latest changes could not be saved, please try again");
      }
      reader = new FileReader();
      reader.addEventListener("error", () => {
        return this.fail("The file could not be read");
      });
      reader.addEventListener("load", () => {
        return this.upload(reader.result);
      });
      return reader.readAsArrayBuffer(file);
    });
  }

  upload(data) {
    if (!this.checkProject()) {
      return;
    }
    return this.app.client.sendUpload({
      name: "prepare_project_replacement",
      project: this.project.id
    }, data, ((msg) => {
      if (!this.checkProject()) {
        return;
      }
      if (msg.name === "project_replacement_ready") {
        return this.confirmBackup(msg.summary);
      } else {
        return this.fail(msg.error);
      }
    }), (progress) => {
      this.progress();
      return this.wait_text.innerText = `${this.app.translator.get("Uploading...")} ${Math.round(progress)}%`;
    });
  }

  confirmBackup(summary) {
    var text;
    if (summary.added.length + summary.changed.length + summary.deleted.length + summary.settings.length === 0) {
      this.cancel();
      text = "This ZIP file is identical to your project, there is nothing to change";
      if (summary.ignored.length > 0) {
        text = "Nothing to change. Some files were ignored because their name or type is not supported";
      }
      this.app.appui.showNotification(this.app.translator.get(text));
      return;
    }
    this.stopWatching();
    return ConfirmDialog.confirm(this.createSummary(summary), this.app.translator.get("Export and continue"), this.app.translator.get("Cancel"), (() => {
      return this.backup();
    }), (() => {
      return this.cancel();
    }));
  }

  backup() {
    if (!this.checkProject()) {
      return;
    }
    this.wait_text.innerText = this.app.translator.get("Exporting your project...");
    return this.app.downloadProjectBackup(this.project, (filename) => {
      var text;
      if (!this.checkProject()) {
        return;
      }
      if (filename == null) {
        return this.fail("The export of your project failed. Nothing was replaced.");
      }
      text = this.app.translator.get("Your current project was exported to %FILE%. Please check that this file is in your downloads, then confirm the replacement.");
      text = this.escape(text).replace("%FILE%", () => {
        return `<b>${this.escape(filename)}</b>`;
      });
      return ConfirmDialog.confirm(text, this.app.translator.get("Replace project"), this.app.translator.get("Cancel"), (() => {
        return this.replace();
      }), (() => {
        return this.cancel();
      }));
    });
  }

  replace() {
    if (!this.checkProject()) {
      return;
    }
    this.progress();
    this.wait_text.innerText = this.app.translator.get("Replacing files...");
    return this.app.client.sendRequest({
      name: "replace_project",
      project: this.project.id
    }, (msg) => {
      if (msg.name === "project_replaced") {
        this.setWorking(false);
        this.app.projectReplaced(this.project.id);
        return this.app.appui.showNotification(this.app.translator.get("Your project was replaced successfully"));
      } else {
        return this.fail(msg.error);
      }
    });
  }

  checkProject() {
    if (!this.working) {
      return false;
    } else if (this.app.project !== this.project) {
      this.cancel();
      return false;
    } else {
      return true;
    }
  }

  cancel() {
    this.app.client.sendRequest({
      name: "cancel_project_replacement"
    });
    return this.setWorking(false);
  }

  fail(error) {
    this.setWorking(false);
    return this.app.appui.showNotification(this.app.translator.get(error || "Project import failed"));
  }

  progress() {
    this.stopWatching();
    return this.timeout = setTimeout((() => {
      return this.fail("No response from the server, please reload the page and check your project");
    }), 120000);
  }

  stopWatching() {
    if (this.timeout != null) {
      clearTimeout(this.timeout);
    }
    return this.timeout = null;
  }

  setWorking(working) {
    this.working = working;
    this.stopWatching();
    if (this.working) {
      this.progress();
      if (document.activeElement != null) {
        document.activeElement.blur();
      }
      this.wait_text.innerText = this.app.translator.get("Please wait...");
      document.body.appendChild(this.wait);
      return this.wait.style.display = "block";
    } else {
      return this.wait.style.display = "none";
    }
  }

  escape(text) {
    var div;
    div = document.createElement("div");
    div.innerText = text;
    return div.innerHTML;
  }

  createSummary(summary) {
    var compare, get, html, i, len, w, warnings;
    get = (text) => {
      return this.escape(this.app.translator.get(text));
    };
    warnings = [];
    compare = (text, imported, current) => {
      if (imported !== current) {
        text = get(text).replace("%IMPORTED%", () => {
          return `<b>${this.escape(imported)}</b>`;
        });
        return warnings.push(text.replace("%CURRENT%", () => {
          return `<b>${this.escape(current)}</b>`;
        }));
      }
    };
    compare("The title is different: %IMPORTED% in the ZIP file, %CURRENT% here", summary.title, this.project.title);
    compare("The slug is different: %IMPORTED% in the ZIP file, %CURRENT% here", summary.slug, this.project.slug);
    if (summary.outdated) {
      warnings.push(get("This project was modified online after the ZIP file was exported. These modifications will be lost."));
    }
    html = `<h3>${get("Replace the contents of this project?")}</h3>`;
    if (warnings.length > 0) {
      html += "<div class='replace-warnings'>";
      for (i = 0, len = warnings.length; i < len; i++) {
        w = warnings[i];
        html += `<p><i class='fa fa-exclamation-triangle'></i> ${w}</p>`;
      }
      html += "</div>";
    }
    html += this.createFileList(get("Files added"), summary.added);
    html += this.createFileList(get("Files changed"), summary.changed);
    html += this.createFileList(get("Files deleted"), summary.deleted);
    html += this.createFileList(get("Files ignored (name or type not supported)"), summary.ignored);
    html += this.createFileList(get("Settings changed"), summary.settings);
    html += `<p>${get("The title, slug, description and public status of your project will not change.")}</p>`;
    html += `<p>${get("Your current project will first be exported to your computer.")}</p>`;
    return `<div class='replace-summary'>${html}</div>`;
  }

  createFileList(title, list) {
    var f, items;
    if (list.length === 0) {
      return "";
    }
    items = ((function() {
      var i, len, results;
      results = [];
      for (i = 0, len = list.length; i < len; i++) {
        f = list[i];
        results.push(this.escape(f.replace(/-/g, "/")));
      }
      return results;
    }).call(this)).join("<br>");
    return `<details><summary>${title}: <b>${list.length}</b></summary><div>${items}</div></details>`;
  }

};
