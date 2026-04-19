const output = document.getElementById('output');

document.querySelectorAll('.nav').forEach(btn => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('.nav').forEach(x => x.classList.remove('active'));
    document.querySelectorAll('.view').forEach(x => x.classList.remove('active'));
    btn.classList.add('active');
    document.getElementById(btn.dataset.view).classList.add('active');
  });
});

function writeOutput(data) {
  output.textContent = JSON.stringify(data, null, 2);
}

function formToObject(form) {
  const data = {};
  new FormData(form).forEach((value, key) => {
    data[key] = value;
  });
  if (data.approvedApps) {
    data.approvedApps = data.approvedApps.split(/\r?\n/).map(x => x.trim()).filter(Boolean);
  }
  return data;
}

document.querySelectorAll('form[data-endpoint]').forEach(form => {
  form.addEventListener('submit', async e => {
    e.preventDefault();
    output.textContent = 'Running...';
    const res = await fetch(form.dataset.endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(formToObject(form))
    });
    writeOutput(await res.json());
  });
});

document.getElementById('loadCloud').addEventListener('click', async () => {
  output.textContent = 'Loading cloud summary...';
  const res = await fetch('api/cloud/summary');
  writeOutput(await res.json());
});
