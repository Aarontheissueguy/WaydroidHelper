import QtQuick 2.7
import Lomiri.Components 1.3
import QtQuick.Layouts 1.3
import Qt.labs.settings 1.0
import io.thp.pyotherside 1.4
import Lomiri.Components.Popups 1.3

Page {
    id: installerPage
    header: PageHeader {
        id: header
        title: i18n.tr("Install Waydroid")
        opacity: 1
        trailingActionBar {
            actions: [
                Action {
                    id: gappsAction
                    iconName: "google-plus-symbolic"
                    text: i18n.tr("GAPPS")
                    enabled: !running
                    onTriggered: PopupUtils.open(gapps)
                }
            ]
        }
    }

    property var gAPPS: false
    property var needsCustomImages: false
    property bool completed: false
    property bool running: false

    property string state: "initial"
    property var states: new Map([
        [ "initial", i18n.tr("By pressing 'start' the installation will, well... start. The installer will let you know what it is currently doing. The installation might take a while. You can safely use other apps or turn off the screen, but don't close this one.") ],
        [ "starting", i18n.tr("Installation starting") ],
        [ "dl.init.gapps", i18n.tr("Preparing to download system image (with GAPPS)") ],
        [ "dl.init.vanilla", i18n.tr("Preparing to download system image") ],
        [ "dl.gapps", i18n.tr("Downloading system image (with GAPPS)") ],
        [ "dl.vanilla", i18n.tr("Downloading system image") ],
        [ "dl.vendor", i18n.tr("Downloading vendor image") ],
        [ "validate.system", i18n.tr("Validating system image") ],
        [ "validate.vendor", i18n.tr("Validating vendor image") ],
        [ "extract.system", i18n.tr("Extracting system image") ],
        [ "extract.vendor", i18n.tr("Extracting vendor image") ],
        [ "complete", i18n.tr("Installation complete!") ],
    ])

    function startInstallation(password) {
        installerPage.running = true;
        root.setAppLifecycleExemption();
        python.call('installer.install', [ password, gAPPS, needsCustomImages ]);
    }

    function showPasswordPrompt() {
        if (root.inputMethodHints === null) {
            startInstallation('');
            return;
        }

        PopupUtils.open(passwordPrompt);
    }

    Connections {
        target: python

        onState: { // (string id, bool hasProgress)
            if (!installerPage.states.has(id)) {
                console.log('unknown state', id);
                return;
            }

            if (id === installerPage.state && hasProgress === !progress.indeterminate) {
                return;
            }

            progress.indeterminate = !hasProgress;
            installerPage.state = id;

            if (id === "complete") {
                installerPage.completed = true;
                installerPage.running = false;
                root.unsetAppLifecycleExemption();
            }
        }

        onDownloadProgress: { // (real current, real target, real speed, string unit)
            progress.maximumValue = target
            progress.value = current;
            if (speed > 1000 && unit === 'kB/s') {
                speed = speed / 1000;
                unit = 'MB/s'
            }

            progressText.text = `${current.toFixed(2)} MB/${target.toFixed(2)} MB (${speed.toFixed(2)} ${unit})`;
        }
    }

    ColumnLayout {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
        }
        spacing: units.gu(2)

        Component.onCompleted: {
            PopupUtils.open(dialogInstall);
            python.call('installer.needs_custom_images', [], function (needsCustom) {
                if (needsCustom) {
                    python.call('installer.supports_a16_images', [], function (supports_a16_images) {
                        if (!supports_a16_images) {
                            PopupUtils.open(dialogMustUpgrade);
                        } else {
                            PopupUtils.open(dialogCustom);
                        }
                    });
                }
            });
        }

        Label {
            id: content
            text: installerPage.states.get(installerPage.state)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: installerPage.width / 1.5
        }

        ProgressBar {
            id: progress
            visible: running
            indeterminate: true
            value: 0
            Layout.alignment: Qt.AlignHCenter
        }

        Label {
            id: progressText
            visible: running
            opacity: progress.indeterminate ? 0 : 1
            Layout.alignment: Qt.AlignHCenter
        }

        Button {
            id: startButton
            visible: !running
            color: theme.palette.normal.positive
            text: installerPage.completed ? i18n.tr("Ok") : i18n.tr("Start")
            Layout.alignment: Qt.AlignHCenter

            onClicked: {
                if (!installerPage.completed) {
                    showPasswordPrompt();
                    return;
                }

                pageStack.pop();
            }
        }
    }

    Component {
        id: dialogInstall

        Dialog {
            id: dialogueInstall
            title: i18n.tr("Disclaimer!")

            Label {
                text: i18n.tr("You are about to use an experimental Waydroid installer! <br> You can check if your device is supported on <a href=\"https://devices.ubuntu-touch.io\">https://devices.ubuntu-touch.io</a>") + i18n.tr(" <br><br> There is absolutely no warranty for this to work! Do not use this installer if you dont want to risk to brick your device permenantly (,which is highly unlikely though)!")
                wrapMode: Text.Wrap
                onLinkActivated: Qt.openUrlExternally(link)
            }

            Button {
                text: i18n.tr ("I understand the risk")
                color: theme.palette.normal.negative
                onClicked: PopupUtils.close(dialogueInstall)
            }

            Button {
                text: i18n.tr("Cancel")
                onClicked: {
                    PopupUtils.close(dialogueInstall);
                    pageStack.pop();
                }
            }
        }
    }

    Component {
        id: dialogMustUpgrade

        Dialog {
            id: dialogueMustUpgrade
            title: i18n.tr("You must upgrade!")

            Label {
		    text: i18n.tr("Your device needs Android 14+ images for Waydroid to work but the currently installed Ubuntu Touch build doesn't support them. <br><br> Please upgrade to 24.04-2.1 or above (alternatively switch to 24.04-2.x daily update channel) and try again!")
                wrapMode: Text.Wrap
            }

            Button {
                text: i18n.tr("Ok")
                onClicked: {
                    PopupUtils.close(dialogueMustUpgrade);
                    pageStack.pop();
                }
            }
        }
    }

    Component {
        id: dialogCustom

        Dialog {
            id: dialogueCustom
            title: i18n.tr("Disclaimer!")

            Label {
                text: i18n.tr("Waydroid doesn't support OTAs for Android versions past 13 just yet. Your device can still run unofficial Android 16 images (with some additional bugs) from <a href=\"https://volla.tech/filedump/waydroid-16\">https://volla.tech/filedump/waydroid-16</a> which Waydroid Helper can setup (excluding GAPPS). <br><br> Keep in mind currently you must also add the \"Waydroid Stop app\" icon to your drawer; Waydroid sessions are still left running in the background despite the window being visually closed, and the UI cannot be brought back up conveniently otherwise afterward. <br><br> Do you want to continue?")
                wrapMode: Text.Wrap
                onLinkActivated: Qt.openUrlExternally(link)
            }

            Button {
                text: i18n.tr("Yes")
                color: theme.palette.normal.negative
                onClicked: {
                    needsCustomImages = true;
                    gappsAction.visible = false;
                    PopupUtils.close(dialogueCustom);
                }
            }

            Button {
                text: i18n.tr("Cancel")
                onClicked: {
                    PopupUtils.close(dialogueCustom);
                    pageStack.pop();
                }
            }
        }
    }

    Component {
        id: passwordPrompt

        PasswordPrompt {
            id: passPrompt

            onPassword: {
                startInstallation(password);
            }
        }
    }

    Component {
        id: gapps

        Dialog {
            id: gappsPrompt
            title: i18n.tr("Google Apps")

            Label {
                text: i18n.tr("You can install a special version of Waydroid that comes with google apps. (I personally do not recommend this as it will result in worse privacy.)")
                wrapMode: Text.Wrap
            }

            Button {
                text: i18n.tr("Enable GAPPS")
                color: theme.palette.normal.focus
                onClicked: {
                    gAPPS = true;
                    PopupUtils.close(gappsPrompt);
                }
            }

            Button {
                text: i18n.tr("Cancel")
                onClicked: {
                    PopupUtils.close(gappsPrompt);
                }
            }
        }
    }

    Python {
        id: python

        signal state(string id, bool hasProgress)
        signal downloadProgress(real current, real target, real speed, string unit)

        Component.onCompleted: {
            python.setHandler('state', state);
            python.setHandler('downloadProgress', downloadProgress);
        }

        onError: {
            console.log('python error:', traceback);
        }
    }
}
