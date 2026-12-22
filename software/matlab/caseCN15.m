function c = caseCN15(cfg,Q,dUm,density)
% Формулы (4)–(8) кейса. Q одной ветви в м³/мин, D в м, d в мкм.
validateattributes(Q,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(dUm,{'numeric'},{'real','finite','positive','nonempty'});
validateattributes(density,{'numeric'},{'scalar','real','finite','positive'});
c.velocity = (Q/60)/(.785*cfg.D^2);
c.cyclonePa = 120*(c.velocity/3.5)^2*cfg.rho*c.velocity^2/2;
c.d50_um = 4.5*sqrt(3.5*1930*cfg.D*cfg.mu/(.6*22.2e-6*density*c.velocity));
x = log10(dUm./c.d50_um)/.658;
c.eta8_pct = 100./(1+exp(-1.655*(x-.01868)));
end
