// --------------------------------------------------------------------------------------------------------------------
// <copyright file="InstanceWatcher.cs" company="HandBrake Project (http://handbrake.fr)">
//   This file is part of the HandBrake source code - It may be used under the terms of the GNU General Public License.
// </copyright>
// <summary>
//   Defines the InstanceWatcher type.
// </summary>
// --------------------------------------------------------------------------------------------------------------------

namespace HandBrake.Worker.Watcher
{
    using System;
    using System.Diagnostics;

    using HandBrake.Worker.Logging;
    using HandBrake.Worker.Routing;

    public class InstanceWatcher
    {
        private readonly ApiRouter routerInstance;

        private Process parent;

        public InstanceWatcher(ApiRouter routerInstance)
        {
            this.routerInstance = routerInstance;
        }

        public void Start(int parentProcessId)
        {
            // HB_PID identifies this worker's owner even when several GUIs are open.
            try
            {
                this.parent = Process.GetProcessById(parentProcessId);
                this.parent.Exited += this.ParentExited;
                this.parent.EnableRaisingEvents = true;
            }
            catch (Exception ex) when (ex is ArgumentException || ex is InvalidOperationException)
            {
                // The GUI can exit between launching the worker and attaching the handler.
                this.ParentExited(null, EventArgs.Empty);
            }
        }

        private void ParentExited(object sender, EventArgs e)
        {
            this.parent?.Dispose();
            ConsoleOutput.WriteLine("Kiwi Encoder parent exited. Terminating worker ...");
            this.routerInstance.StopEncode(null);
            this.routerInstance.OnTerminationEvent();
        }
    }
}
